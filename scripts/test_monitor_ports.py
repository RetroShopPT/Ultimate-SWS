"""Offline regression checks for the four-port GitHub monitor."""
import json
import subprocess
import unittest
from unittest.mock import patch

import monitor_ports as monitor


def response(payload):
    return subprocess.CompletedProcess([], 0, stdout=json.dumps(payload))


def failed(detail):
    return subprocess.CalledProcessError(1, ["gh"], stderr="sensitive: " + detail)


class MonitorTests(unittest.TestCase):
    def setUp(self):
        runner = patch.object(monitor.subprocess, "run")
        sleeper = patch.object(monitor.time, "sleep")
        self.run_gh = runner.start()
        self.sleep = sleeper.start()
        self.addCleanup(runner.stop)
        self.addCleanup(sleeper.stop)

    def fixture(self, repo):
        return [
            response({"object": {"sha": "abc"}}),
            response({"tree": [{"path": "Studio", "type": "tree",
                                "sha": monitor.STUDIO_TREES[repo]},
                               {"path": "StudioSparkle", "type": "tree",
                                "sha": monitor.STUDIO_SPARKLE_TREE}]}),
            response([dict(type="file", name=k, sha=v) for k, v in monitor.POLICY.items()]),
            *([response([dict(type="file", name=k, sha=v) for k, v in monitor.WAIT.items()])]
              if repo in monitor.PORTS[2:] else []),
            *(response(dict(type="file", sha=v)) for v in monitor.UPDATES[repo].values()),
        ]

    def test_normal(self):
        for repo in monitor.PORTS:
            self.run_gh.side_effect = self.fixture(repo)
            result = monitor.check(repo)
            self.assertEqual(result["status"], "ok")
            self.assertNotIn("retry", result)
            self.assertNotIn("stage", result)
        self.sleep.assert_not_called()

    def test_only_failed_read_is_repeated_and_drift_still_reported(self):
        repo = monitor.PORTS[0]
        calls = self.fixture(repo)
        calls.insert(2, failed("Bad Gateway (HTTP 502)"))
        calls[-1] = response(dict(type="file", sha="unexpected"))
        self.run_gh.side_effect = calls
        result = monitor.check(repo)
        urls = [call.args[0][-1] for call in self.run_gh.call_args_list]
        self.assertEqual(len(urls), len(calls))
        self.assertEqual(urls[2], urls[3])
        self.assertTrue(urls[2].endswith("metal_pacing?ref=abc"))
        self.assertEqual(result["status"], "review")
        self.assertEqual(result["retry"], "http_502")
        self.assertEqual(result["changed"], [list(monitor.UPDATES[repo])[-1]])
        self.sleep.assert_called_once_with(1)

    def test_retry_budget_spans_the_port(self):
        repo = monitor.PORTS[1]
        self.run_gh.side_effect = [subprocess.TimeoutExpired(["gh"], 25),
                                   self.fixture(repo)[0], failed("connection reset by peer")]
        result = monitor.check(repo)
        self.assertEqual(result["status"], "incomplete")
        self.assertEqual(result["stage"], "tree")
        self.assertEqual(result["retry"], "timeout")
        self.assertEqual(result["failure"], "transport")
        self.assertNotIn("sensitive", json.dumps(result))
        self.sleep.assert_called_once_with(1)

    def test_permanent_and_unknown_failures(self):
        for msg in ("HTTP 401", "HTTP 403", "HTTP 404", "HTTP 429", "rate limit", "other"):
            self.run_gh.side_effect = failed(msg)
            result = monitor.check(monitor.PORTS[0])
            self.assertEqual(result["status"], "incomplete")
            self.assertEqual(result["stage"], "branch")
            self.assertNotIn("sensitive", json.dumps(result))
        self.sleep.assert_not_called()

    def test_transient_recovery(self):
        for repo in monitor.PORTS:
            self.run_gh.side_effect = [failed("HTTP 503"), *self.fixture(repo)]
            result = monitor.check(repo)
            self.assertEqual(result["retry"], "http_503")
            self.assertEqual(result["status"], "ok")

    def test_truncated_result(self):
        repo = monitor.PORTS[0]
        self.run_gh.side_effect = [self.fixture(repo)[0], response({"truncated": True})]
        result = monitor.check(repo)
        self.assertEqual(result["status"], "incomplete")
        self.assertEqual(result["stage"], "tree")
        self.sleep.assert_not_called()


if __name__ == "__main__":
    unittest.main()
