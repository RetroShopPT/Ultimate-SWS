"""Install signed test updates into a disposable clone, entirely on localhost."""
from contextlib import contextmanager
import base64
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import uuid
from urllib.parse import urlsplit


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def command(*args, data=None):
    return subprocess.run(args, input=data, stdout=subprocess.PIPE, check=True, timeout=90).stdout


@contextmanager
def local_server(files, seen):
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            path = urlsplit(self.path).path
            seen.append(path)
            if path not in files:
                self.send_error(404)
                return
            body = files[path]
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Content-Type", "application/xml" if path.endswith(".xml") else "application/zip")
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            thread.join()


def plist(app):
    return app / "Contents/Info.plist"


def read_info(app):
    return plistlib.loads(plist(app).read_bytes())


def package(app, info):
    plist(app).write_bytes(plistlib.dumps(info))
    command("codesign", "--force", "--sign", "-", app)
    command("codesign", "--verify", "--deep", "--strict", app)


def build_driver(root, framework, tag):
    app = root / "Driver.app"
    binary = app / "Contents/MacOS/Driver"
    binary.parent.mkdir(parents=True)
    shutil.copytree(framework, app / "Contents/Frameworks/Sparkle.framework", symlinks=True)
    command("clang", "-fobjc-arc", "-F" + str(framework.parent), "-framework", "Sparkle",
            "-framework", "AppKit", "-Wl,-rpath,@executable_path/../Frameworks",
            Path(__file__).with_name("sparkle_probe.m"), "-o", binary)
    package(app, dict(CFBundleIdentifier="org.example.port-driver." + tag,
                      CFBundleName="Driver", CFBundleExecutable="Driver", LSUIElement=True,
                      CFBundleVersion="1", CFBundlePackageType="APPL", CFBundleShortVersionString="1"))
    return binary


def run(root, source, sdk, base, files, seen):
    tag = uuid.uuid4().hex
    target = root / "target/Probe.app"
    identifier = "org.example.port-test." + tag
    info = read_info(source)
    require(source.suffix == ".app" and not (source / "Contents").is_symlink(),
            "Use a self-contained test app")
    require(info.get("SUVerifyUpdateBeforeExtraction") and info.get("SURequireSignedFeed"),
            "Build the app with signed feeds enabled first")
    # In-memory key pair, never read or write the developer's Keychain.
    key, public = command("swift", "-e", """
        import CryptoKit
        import Foundation
        let key = Curve25519.Signing.PrivateKey()
        print(key.rawRepresentation.base64EncodedString())
        print(key.publicKey.rawRepresentation.base64EncodedString())
    """).splitlines()
    require(len(base64.b64decode(public)) == 32, "invalid test key")
    signer = sdk / "bin/sign_update"
    driver = build_driver(root, sdk / "Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework", tag)
    info.update(CFBundleIdentifier=identifier, SUPublicEDKey=public.decode(), LSUIElement=True,
                SUFeedURL=base + "/appcast.xml", SUEnableAutomaticChecks=False,
                SUAutomaticallyUpdate=False)
    home = root / "home"
    home.mkdir()
    profile = home / "Library/Application Support/UltimateSWS/save"
    profile.mkdir(parents=True)
    marker = profile / "fixture.sav"
    payload = os.urandom(64)
    marker.write_bytes(payload)
    items = []
    for version in (100, 101, 102):
        bundle = target if version == 100 else root / str(version) / target.name
        shutil.copytree(source, bundle, symlinks=True)
        resource = bundle / "Contents/Resources/QA-build.txt"
        resource.parent.mkdir(exist_ok=True)
        require(not resource.is_symlink() and not resource.parent.is_symlink(), "invalid test resource path")
        resource.write_text(str(version), encoding="ascii")
        package(bundle, dict(info, CFBundleVersion=str(version), CFBundleShortVersionString=str(version)))
        if version == 100:
            continue
        archive = root / f"{version}.zip"
        command("ditto", "-c", "-k", "--keepParent", bundle, archive)
        signature = command(signer, "--ed-key-file", "-", "-p", archive, data=key).decode().strip()
        files["/" + archive.name] = archive.read_bytes()
        channel = "<sparkle:channel>beta</sparkle:channel>" if version == 102 else ""
        items.append(f"""<item><title>Test {version}</title><sparkle:version>{version}</sparkle:version>
            {channel}<enclosure url="{base}/{archive.name}" length="{archive.stat().st_size}"
            sparkle:edSignature="{signature}" type="application/octet-stream"/></item>""")
    feed = root / "appcast.xml"
    feed.write_text(f"""<?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
        <channel><title>Probe</title><sparkle:bundleIdentifier>{identifier}</sparkle:bundleIdentifier>
        {''.join(reversed(items))}</channel></rss>""", encoding="utf-8")
    command(signer, "--ed-key-file", "-", feed, data=key)
    good = feed.read_bytes()

    def attempt(label, expected, code=0, beta=False):
        seen.clear()
        before = read_info(target)["CFBundleVersion"]
        env = dict(os.environ, HOME=str(home), CFFIXED_USER_HOME=str(home), PROBE_EXPECT=str(expected))
        env.pop("PROBE_BETA", None)
        if beta:
            env["PROBE_BETA"] = "1"
        log = root / "probe.log"
        with log.open("w") as stream:
            result = subprocess.run([driver], env=env, stderr=stream, timeout=40)
        trace = log.read_text()
        print(label, "exit", result.returncode, "requests", seen, flush=True)
        require(result.returncode == code and "/appcast.xml" in seen, trace)
        if code == 0:
            require(f"selected={expected}" in trace and "installing" in trace, trace)
            for _ in range(150):
                if plist(target).is_file() and read_info(target)["CFBundleVersion"] == str(expected):
                    break
                time.sleep(0.1)
            require(read_info(target)["CFBundleVersion"] == str(expected), "replacement missing: " + trace)
        else:
            require("installing" not in trace and read_info(target)["CFBundleVersion"] == before, trace)
        installed = read_info(target)
        require(installed["CFBundleIdentifier"] == identifier, "target identity changed")
        require((target / "Contents/Resources/QA-build.txt").read_text() == installed["CFBundleVersion"],
                "version and payload do not match")
        require(marker.read_bytes() == payload, "profile marker changed")
        command("codesign", "--verify", "--deep", "--strict", target)
        return trace

    files["/appcast.xml"] = good.replace(b"<title>Probe", b"<title>Other")
    require(files["/appcast.xml"] != good, "test mutation failed")
    attempt("invalid feed", 101, 21)
    require(not any(p.endswith(".zip") for p in seen), "archive requested for rejected feed")
    files["/appcast.xml"] = good
    archive = files["/101.zip"]
    files["/101.zip"] = archive[:-1] + bytes([archive[-1] ^ 1])
    attempt("invalid archive", 101, 21)
    require("/101.zip" in seen, "negative archive test did not fetch the archive")
    files["/101.zip"] = archive
    attempt("stable", 101)
    attempt("stable excludes beta", 101, 20)
    attempt("beta", 102, beta=True)
    print("PASS signed 100 -> 101 -> 102, invalid feed and archive rejected, test profile intact")


if __name__ == "__main__":
    files, seen = {}, []
    with tempfile.TemporaryDirectory(prefix="sparkle-qa-") as directory, local_server(files, seen) as url:
        run(Path(directory), Path(sys.argv[1]).resolve(strict=True),
            Path(os.environ["SPARKLE_SDK"]).resolve(strict=True), url, files, seen)
