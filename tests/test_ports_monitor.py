"""Simulate current, changed and unreachable GitHub refs without a token."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import monitor_ports as monitor


class MonitorTests(unittest.TestCase):
    def fixture(self, path):
        repo = path.split("/")[0]
        if "/git/ref/" in path:
            return {"object": {"sha": "commit"}}
        self.assertTrue(path.endswith("?ref=commit"))
        target = path.split("/contents/")[1].split("?")[0]
        if target in monitor.UPDATES[repo]:
            digest = monitor.UPDATES[repo][target]
            return dict(type="file", sha="changed" if self.modify == target else digest)
        modules = {"shared/metal_pacing": monitor.POLICY, "shared/mac_wait": monitor.WAIT}
        return [dict(name=k, type="file", sha=v) for k, v in modules[target].items()]

    def test_updaters(self):
        for repo in monitor.PORTS:
            with self.subTest(repo=repo), patch.object(monitor, "api", side_effect=self.fixture):
                self.modify = None
                self.assertEqual(monitor.check(repo)["status"], "ok")
                for path in monitor.UPDATES[repo]:
                    self.modify = path
                    result = monitor.check(repo)
                    self.assertEqual(result["status"], "review")
                    self.assertEqual(result["changed"], [path])

    def test_unreachable(self):
        with patch.object(monitor, "api", side_effect=OSError()):
            for repo in monitor.PORTS:
                self.assertEqual(monitor.check(repo)["status"], "incomplete")


if __name__ == "__main__":
    unittest.main()
