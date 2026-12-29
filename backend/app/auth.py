from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Callable

from fastapi import Depends, Header, HTTPException

from .config import settings
from .roles import Role, parse_role
from .store import store


@dataclass
class CurrentUser:
    uid: str
    email: str
    role: Role
    claims: dict[str, Any] = field(default_factory=dict)
    user_doc: dict[str, Any] = field(default_factory=dict)
    disabled: bool = False


def _demo_user(
    demo_user: str, demo_role: str, authorization: str
) -> CurrentUser:
    uid = demo_user.strip()
    if not uid and authorization.startswith("Bearer demo:"):
        uid = authorization.removeprefix("Bearer demo:").split(":", 1)[0]
    uid = uid or "demo-user"
    role_value = demo_role.strip() or None
    doc = store.ensure_user_doc(
        uid,
        f"{uid}@demo.local",
        demo_role=role_value,
    )
    role = parse_role(doc.get("role"))
    return CurrentUser(
        uid=uid,
        email=str(doc.get("email") or f"{uid}@demo.local"),
        role=role,
        claims={"demo": True, "role": role.value},
        user_doc=doc,
        disabled=bool(doc.get("disabled", False)),
    )


def get_current_user(
    authorization: str = Header(default=""),
    x_demo_user: str = Header(default=""),
    x_demo_role: str = Header(default=""),
) -> CurrentUser:
    if settings.demo_mode:
        user = _demo_user(x_demo_user, x_demo_role, authorization)
        if user.disabled:
            raise HTTPException(status_code=403, detail="Account is suspended.")
        return user

    if not authorization.startswith("Bearer "):
        raise HTTPException(
            status_code=401, detail="Authentication required."
        )
    token = authorization.removeprefix("Bearer ").strip()
    if not token:
        raise HTTPException(status_code=401, detail="Authentication required.")
    try:
        from firebase_admin import auth as fb_auth

        claims = fb_auth.verify_id_token(token, check_revoked=True)
    except Exception:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired authentication token.",
        )
    uid = str(claims.get("uid") or claims.get("user_id") or "")
    if not uid:
        raise HTTPException(status_code=401, detail="Invalid authentication token.")
    doc = store.ensure_user_doc(uid, claims.get("email"))
    if bool(doc.get("disabled", False)):
        raise HTTPException(status_code=403, detail="Account is suspended.")
    role = parse_role(doc.get("role"))
    return CurrentUser(
        uid=uid,
        email=str(doc.get("email") or claims.get("email") or ""),
        role=role,
        claims=claims,
        user_doc=doc,
    )


def require_roles(*allowed: Role | str) -> Callable[..., CurrentUser]:
    allowed_values = {
        role.value if isinstance(role, Role) else str(role) for role in allowed
    }

    def dependency(user: CurrentUser = Depends(get_current_user)) -> CurrentUser:
        if user.role.value not in allowed_values:
            raise HTTPException(
                status_code=403,
                detail="You do not have permission to perform this action.",
            )
        return user

    return dependency


def get_uid(user: CurrentUser = Depends(get_current_user)) -> str:
    return user.uid


# Backwards-compatible alias for older imports.
def user_id(authorization: str = Header(default="")) -> str:
    return get_current_user(authorization=authorization).uid
