"""Configure an opt-in Ultimate SWS build. No keys are generated here."""
from pathlib import Path
import os
import plistlib
import shutil
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "shared/sparkle"))
from check_bundle import check, validate_settings

BUNDLE = "pt.retroshop.ultimatesws"


def settings(env):
    build = env.get("SWOS_BUILD", "")
    if not build.isascii() or not build.isdecimal() or int(build) <= 0:
        raise ValueError("set SWOS_BUILD to a positive integer")
    result = dict(CFBundleVersion=build, SUFeedURL=env.get("SWOS_FEED_URL"),
                  SUPublicEDKey=env.get("SWOS_PUBLIC_KEY"),
                  SUEnableAutomaticChecks=False, SUAutomaticallyUpdate=False,
                  SURequireSignedFeed=True, SUVerifyUpdateBeforeExtraction=True,
                  SUSignedFeedFailureExpirationInterval=0)
    validate_settings(dict(result, CFBundleIdentifier=BUNDLE), BUNDLE)
    return result


def os_version(version):
    parts = [int(x) for x in version.split(".")]
    return parts + [0] * (3 - len(parts))


def embed(app, sdk, config):
    root = app / "Contents"
    plist = root / "Info.plist"
    info = plistlib.loads(plist.read_bytes())
    info.update(config)
    validate_settings(info, BUNDLE)
    framework = sdk / "Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
    metadata = plistlib.loads((framework / "Resources/Info.plist").read_bytes())
    sdk_version = os_version(metadata["CFBundleShortVersionString"])
    if sdk_version[0] != 2 or sdk_version < os_version("2.9"):
        raise ValueError("signed feeds require Sparkle 2.9 or later in the 2.x series")
    if sdk_version >= os_version("2.11"):
        info["SURequireFeedBundleIdentifier"] = True
    minimum = metadata.get("LSMinimumSystemVersion")
    if minimum and os_version(info["LSMinimumSystemVersion"]) < os_version(minimum):
        raise ValueError(f"Sparkle requires MACOS_MIN={minimum} or newer")
    shutil.copytree(framework, root / "Frameworks/Sparkle.framework", symlinks=True)
    shutil.copyfile(sdk / "LICENSE", root / "Resources/LICENSE-Sparkle.txt")
    plist.write_bytes(plistlib.dumps(info))
    check(app, BUNDLE, config["SUFeedURL"])


if __name__ == "__main__":
    try:
        config = settings(os.environ)
        sdk = Path(os.environ["SPARKLE_SDK"])
        if not (sdk / "LICENSE").is_file():
            raise ValueError("missing Sparkle distribution license")
        if sys.argv[1] != "--validate":
            embed(Path(sys.argv[1]), sdk, config)
    except (KeyError, OSError, ValueError) as error:
        sys.exit(f"Sparkle configuration failed: {error}")
