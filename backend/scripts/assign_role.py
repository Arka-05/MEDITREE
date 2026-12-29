#!/usr/bin/env python3
"""Assign a MediTree role using Firebase Admin credentials.

This script requires real Firebase service-account credentials and must not be
used with DEMO_MODE=1. Run from the backend directory:

    python scripts/assign_role.py --uid <firebase-uid> --role doctor
    python scripts/assign_role.py --email admin@example.com --role admin
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.config import settings  # noqa: E402
from app.roles import PROVIDER_ROLES, ROLE_COLLECTIONS, ROLE_LABELS, Role  # noqa: E402
from app.store import now_iso, store  # noqa: E402


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Assign a role to a MediTree user.")
    target = parser.add_mutually_exclusive_group(required=True)
    target.add_argument("--uid", help="Firebase user UID")
    target.add_argument("--email", help="Firebase user email")
    parser.add_argument(
        "--role",
        required=True,
        choices=[role.value for role in Role],
        help="Role to assign",
    )
    parser.add_argument(
        "--name",
        default="",
        help="Optional provider business name when provisioning a provider profile",
    )
    return parser


def main() -> int:
    if settings.demo_mode:
        print("DEMO_MODE=1 is not allowed for role assignment.", file=sys.stderr)
        return 2
    args = build_parser().parse_args()

    from firebase_admin import auth as fb_auth

    uid = args.uid
    email = args.email
    if email and not uid:
        user = fb_auth.get_user_by_email(email)
        uid = user.uid
    user = fb_auth.get_user(uid)
    email = email or user.email or ""
    role = Role(args.role)
    timestamp = now_iso()
    store.ensure_user_doc(uid, email)
    update = {
        "role": role.value,
        "updatedAt": timestamp,
    }
    claims = {"role": role.value}
    if role in PROVIDER_ROLES:
        update["providerType"] = role.value
        update["providerStatus"] = "approved"
        claims["providerType"] = role.value
        collection = ROLE_COLLECTIONS[role]
        if not store.get_doc((collection, uid)):
            store.set_doc(
                (collection, uid),
                {
                    "uid": uid,
                    "providerType": role.value,
                    "contactName": args.name or user.display_name or "",
                    "businessName": args.name or user.display_name or "",
                    "email": email,
                    "phone": user.phone_number or "",
                    "verificationStatus": "approved",
                    "approvedBy": "script",
                    "approvedAt": timestamp,
                    "createdAt": timestamp,
                    "updatedAt": timestamp,
                },
            )
    store.update_doc(("users", uid), update)
    fb_auth.set_custom_user_claims(uid, claims)
    print(f"Assigned role '{role.value}' to {uid} ({email or 'no email'}).")
    print(f"Label: {ROLE_LABELS[role]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
