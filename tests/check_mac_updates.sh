#!/bin/bash
# Exercise the production menu in a disposable, offline Cocoa application.
set -euo pipefail
cd "$(dirname "$0")/.."
fw="${SPARKLE_SDK:?Set SPARKLE_SDK}/Sparkle.xcframework/macos-arm64_x86_64"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/MenuCheck.app"
mkdir -p "$app/Contents/"{Frameworks,MacOS}
cp -R "$fw/Sparkle.framework" "$app/Contents/Frameworks/"
clang -fobjc-arc -F"$fw" -framework Sparkle -framework AppKit \
    -Wl,-rpath,@executable_path/../Frameworks src/mac_updates.m tests/mac_updates.m \
    -o "$app/Contents/MacOS/MenuCheck"
python3 -B - "$app" <<'PY'
import base64, os, plistlib, sys, uuid
from pathlib import Path
info = dict(CFBundleIdentifier="org.example.sws-test-" + uuid.uuid4().hex,
            CFBundleExecutable="MenuCheck", CFBundleName="MenuCheck",
            CFBundlePackageType="APPL", CFBundleVersion="1", CFBundleShortVersionString="1.0",
            SUFeedURL="https://example.invalid/sws.xml", SUEnableAutomaticChecks=False,
            SUPublicEDKey=base64.b64encode(os.urandom(32)).decode())
(Path(sys.argv[1]) / "Contents/Info.plist").write_bytes(plistlib.dumps(info))
PY
codesign --force --sign - "$app"
"$app/Contents/MacOS/MenuCheck"
