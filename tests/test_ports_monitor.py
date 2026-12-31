"""Simulate current, changed and unreachable GitHub refs without a token."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import monitor_ports as monitor


class MonitorTests(unittest.TestCase):
    def fixture(self, path, report):
        self.assertIn("stage", report)
        repo = path.split("/")[0]
        self.assertEqual(report["repo"], repo)
        if "/git/ref/" in path:
            return {"object": {"sha": "commit"}}
        if path.endswith("/git/trees/commit"):
            if self.modify == "truncated":
                return {"truncated": True, "tree": []}
            digest = "changed" if self.modify == "Studio" else monitor.STUDIO_TREES[repo]
            if self.modify == "wrong_game":
                other = next(r for r in monitor.PORTS if r != repo)
                digest = monitor.STUDIO_TREES[other]
            item = dict(path="Studio", type="tree", sha=digest)
            entries = [] if self.modify == "missing" else [item]
            if self.modify != "missing_updater":
                entries.append(dict(path="StudioSparkle",
                                    type="blob" if self.modify == "wrong_type" else "tree",
                                    sha="changed" if self.modify == "updater"
                                    else monitor.STUDIO_SPARKLE_TREE))
            return {"tree": entries}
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

    def test_studio(self):
        self.assertEqual(len(set(monitor.STUDIO_TREES.values())), len(monitor.PORTS))
        for repo in monitor.PORTS:
            with self.subTest(repo=repo), patch.object(monitor, "api", side_effect=self.fixture):
                self.modify = None
                self.assertEqual(monitor.check(repo)["studio_tree"], monitor.STUDIO_TREES[repo])
                for self.modify in ("Studio", "missing", "wrong_game"):
                    result = monitor.check(repo)
                    self.assertEqual(result["status"], "review")
                    self.assertEqual(result["changed"], ["Studio"])
                self.modify = "truncated"
                self.assertEqual(monitor.check(repo)["status"], "incomplete")

    def test_studio_sparkle(self):
        for repo in monitor.PORTS:
            with self.subTest(repo=repo), patch.object(monitor, "api", side_effect=self.fixture):
                self.modify = None
                self.assertEqual(monitor.check(repo)["studio_sparkle_tree"],
                                 monitor.STUDIO_SPARKLE_TREE)
                for self.modify in ("updater", "missing_updater", "wrong_type"):
                    result = monitor.check(repo)
                    self.assertEqual(result["status"], "review")
                    self.assertEqual(result["changed"], ["StudioSparkle"])

    def test_unreachable(self):
        with patch.object(monitor, "api", side_effect=OSError()):
            for repo in monitor.PORTS:
                self.assertEqual(monitor.check(repo)["status"], "incomplete")


if __name__ == "__main__":
    unittest.main()
