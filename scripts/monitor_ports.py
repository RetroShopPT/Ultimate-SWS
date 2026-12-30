"""Read-only GitHub integrity check. Requires an authenticated gh CLI."""
import concurrent.futures
import datetime
import json
import subprocess
import sys

PORTS = ("Ultimate-SWS", "Lotus2Recomp", "DonPachi-Recomp", "offroad-recomp")
POLICY = {
    "module.modulemap": "3d8bb4527b5e62b0b1687a5002107c4cfd2bf87f",
    "test_ump.c": "8ecc4cc4047213c5d6e1806fb04edf0cc6c73b8f",
    "ump.h": "97ceab79aa1bf0f664a56e1bf797cfb2c23a5ae4",
}
WAIT = {
    "mac_wait.h": "40e61999e5286080fbc3513dafc6c14ac6b33088",
    "test_mac_wait.c": "76954f307842d03853a20b3b88565a8c87376ae6",
}


# Only compare metadata here. Never execute code downloaded by the monitor.
# Launchers are independent. Changing one should not rebaseline the other three.
STUDIO_TREES = {
    "Ultimate-SWS": "fb2bdcb5587e3ffa829fa04079c90f822594c1a6",
    "Lotus2Recomp": "5caaff3fee25096ffe686b6809fbe4f040425374",
    "DonPachi-Recomp": "a2cd2bce5fbadbcc62b306e94ca9c38597cd4bb5",
    "offroad-recomp": "e4e04907aeaec952732257e81d7789ff4947f5d4",
}
BUNDLE_CHECK = "a18a9098cbffd9855832574af2354c7d666c125b"
UPDATES = {
    "Ultimate-SWS": {
        "shared/sparkle/check_bundle.py": BUNDLE_CHECK,
        "src/mac_updates.m": "6c9ffd5e98070f7dbeecfcb5a66af04efbd76370",
        "scripts/configure_sparkle.py": "45e660c88bc89dc030a427c994965b05290bc4b7",
    },
    "Lotus2Recomp": {
        "preview/SparkleUpdates.swift": "11b28cbb8a6bd571c63c47a9b9f87ba806ef51c2",
    },
    "DonPachi-Recomp": {
        "shared/sparkle/check_bundle.py": BUNDLE_CHECK,
        "macos/sparkle_config.py": "7fbc79aa37c0df676299ae5548a2116b868e9c56",
    },
    "offroad-recomp": {
        "tools/sparkle/offroad.json": "df5b0d0406fc3093a16e4293664f98f428013fd5",
        "tools/sparkle/check_catalog.py": "8ee3429a7c4acb174f7c56212a2f4987011d447e",
    },
}


def api(path):
    result = subprocess.run(["gh", "api", "repos/RetroShopPT/" + path],
                            capture_output=True, timeout=25, check=True)
    return json.loads(result.stdout)


def check(repo):
    branch = "nc29-shared-metal" if repo == "Lotus2Recomp" else "shared-metal-pacing"
    report = {"repo": repo, "status": "incomplete"}
    try:
        sha = api(repo + "/git/ref/heads/experimental/" + branch)["object"]["sha"]
        report["sha"] = sha
        modules = {"metal_pacing": POLICY}
        if repo in PORTS[2:]:
            modules["mac_wait"] = WAIT
        changed = []
        root = api(f"{repo}/git/trees/{sha}")
        if root.get("truncated"):
            raise ValueError("Incomplete root tree")
        studio = next((f["sha"] for f in root["tree"]
                       if f["path"] == "Studio" and f["type"] == "tree"), None)
        report["studio_tree"] = studio
        if studio != STUDIO_TREES[repo]:
            changed.append("Studio")
        for module, expected in modules.items():
            items = api(f"{repo}/contents/shared/{module}?ref={sha}")
            actual = {f["name"]: f["sha"] for f in items if f["type"] == "file"}
            changed.extend(module + "/" + k for k, v in expected.items() if actual.get(k) != v)
        for path, digest in UPDATES[repo].items():
            item = api(f"{repo}/contents/{path}?ref={sha}")
            if item["type"] != "file" or item["sha"] != digest:
                changed.append(path)
        report["updater_files"] = len(UPDATES[repo])
        report.update(status="review" if changed else "ok", changed=changed)
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError) as error:
        report["error"] = type(error).__name__
    return report


if __name__ == "__main__":
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        results = list(pool.map(check, PORTS))
    print(json.dumps({"utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
                      "results": results}))
    sys.exit(int(any(r["status"] != "ok" for r in results)))
