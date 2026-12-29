#!/usr/bin/env python3
"""Bootstrap the first MediTree administrator account."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from assign_role import main as assign_role_main  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Bootstrap a MediTree administrator account."
    )
    target = parser.add_mutually_exclusive_group(required=True)
    target.add_argument("--uid", help="Firebase user UID")
    target.add_argument("--email", help="Firebase user email")
    args = parser.parse_args()
    forwarded = [
        "--role",
        "admin",
    ]
    if args.uid:
        forwarded.extend(["--uid", args.uid])
    if args.email:
        forwarded.extend(["--email", args.email])
    sys.argv = [sys.argv[0], *forwarded]
    return assign_role_main()


if __name__ == "__main__":
    raise SystemExit(main())
