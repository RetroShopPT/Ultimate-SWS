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
BUNDLE_CHECK = "a18a9098cbffd9855832574af2354c7d666c125b"
UPDATES = {
    "Ultimate-SWS": {
        "shared/sparkle/check_bundle.py": BUNDLE_CHECK,
        "src/mac_updates.m": "f159d4313301aee9e0f13a44723555c1716b1a3f",
        "scripts/configure_sparkle.py": "303eb10a0c8cda691ddec2c435d3f3333c8f7787",
    },
    "Lotus2Recomp": {
        "preview/SparkleUpdates.swift": "8224c67b1a2de72616592d5c2dfd53f8b22bc3b2",
    },
    "DonPachi-Recomp": {
        "shared/sparkle/check_bundle.py": BUNDLE_CHECK,
        "macos/sparkle_config.py": "e0980eb7d7f95081e9c3aa0e11bdfb4ee1d5a3d5",
    },
    "offroad-recomp": {
        "tools/sparkle/offroad.json": "df5b0d0406fc3093a16e4293664f98f428013fd5",
        "tools/sparkle/check_catalog.py": "4939e6fcba27c68a9ed6d8715b8bbde1b5e248a8",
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
