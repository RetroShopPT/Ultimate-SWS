"""Compare the shared pacing policy and its tests across local checkouts."""
import argparse
import hashlib
from pathlib import Path
import sys

MODULE = Path("shared/metal_pacing")
REFERENCE = Path(__file__).resolve().parents[1]
FILES = ("ump.h", "module.modulemap", "test_ump.c")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkout", type=Path, nargs="+", help="Root of a port checkout")
    args = parser.parse_args()
    failed = False
    for name in FILES:
        relative = MODULE / name
        try:
            expected = (REFERENCE / relative).read_bytes()
        except OSError as error:
            print(f"Cannot read reference: {error}", file=sys.stderr)
            return 1
        print(f"{hashlib.sha256(expected).hexdigest()}  {relative}")
        for root in args.checkout:
            path = root / relative
            try:
                content = path.read_bytes()
            except OSError as error:
                print(f"Cannot read peer: {error}", file=sys.stderr)
                failed = True
                continue
            if content != expected:
                print(f"Mismatch: {path}", file=sys.stderr)
                failed = True
    if failed:
        return 1
    print(f"PASS {len(FILES)} identical files across {len(args.checkout) + 1} checkouts")
    return 0


if __name__ == "__main__":
    sys.exit(main())
