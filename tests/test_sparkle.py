"""Portable offline tests for optional Ultimate SWS updates."""
import base64
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from configure_sparkle import BUNDLE, settings, validate_settings, os_version


class UpdateTests(unittest.TestCase):
    def setUp(self):
        self.env = dict(SWOS_BUILD="20261230", SWOS_FEED_URL="https://example.invalid/sws.xml",
                        SWOS_PUBLIC_KEY=base64.b64encode(bytes(range(32))).decode())

    def test_manual_default(self):
        info = settings(self.env)
        self.assertFalse(info["SUEnableAutomaticChecks"])
        self.assertFalse(info["SUAutomaticallyUpdate"])
        self.assertEqual(info["CFBundleVersion"], self.env["SWOS_BUILD"])

    def test_signed_metadata_and_archives(self):
        info = settings(self.env)
        self.assertIs(info["SURequireSignedFeed"], True)
        self.assertIs(info["SUVerifyUpdateBeforeExtraction"], True)
        self.assertEqual(info["SUSignedFeedFailureExpirationInterval"], 0)

    def test_minimum_system(self):
        self.assertEqual(os_version("12.0.0"), os_version("12"))
        self.assertLess(os_version("11.9"), os_version("12.0"))
        self.assertGreater(os_version("12.10"), os_version("12.9"))

    def test_missing_settings(self):
        for key in self.env:
            with self.subTest(key=key), self.assertRaises(ValueError):
                settings({k: v for k, v in self.env.items() if k != key})

    def test_invalid_key(self):
        for value in ("!", "AA==", self.env["SWOS_PUBLIC_KEY"] + "\n"):
            with self.subTest(key=value), self.assertRaises(ValueError):
                settings(dict(self.env, SWOS_PUBLIC_KEY=value))

    def test_invalid_url(self):
        for value in ("http://example.invalid/feed", "https://", "https://user@example.invalid",
                      "https://invalid:wrong/feed", "https://a/b#fragment", "https://x/ a"):
            with self.subTest(url=value), self.assertRaises(ValueError):
                settings(dict(self.env, SWOS_FEED_URL=value))

    def test_invalid_build(self):
        for value in ("0", "1.5", "-1", "unknown"):
            with self.subTest(build=value), self.assertRaises(ValueError):
                settings(dict(self.env, SWOS_BUILD=value))

    def test_mixed_app_or_feed(self):
        info = dict(settings(self.env), CFBundleIdentifier=BUNDLE)
        with self.assertRaises(ValueError):
            validate_settings(info, "org.example.other")
        with self.assertRaises(ValueError):
            validate_settings(info, BUNDLE, "https://example.invalid/another.xml")


if __name__ == "__main__":
    unittest.main()
