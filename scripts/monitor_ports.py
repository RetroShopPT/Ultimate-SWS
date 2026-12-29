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
