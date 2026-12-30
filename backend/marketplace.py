import os
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, Header

DEMO = os.getenv("DEMO_MODE") == "1"
ADMIN_EMAILS = {
    e.strip().lower()
    for e in os.getenv("ADMIN_EMAILS", "").split(",")
    if e.strip()
}

router = APIRouter(prefix="/api", tags=["Marketplace"])

# In-memory fallback for DEMO_MODE
demo_store = {
    "users": {},
    "provider_profiles": {},
    "service_listings": {},
    "orders": {},
    "admin_audit_logs": {},
}

def _now() -> str:
    return datetime.now(timezone.utc).isoformat()

def _db():
    from firebase_admin import firestore
    return firestore.client()

def _get_doc(col: str, doc_id: str):
    if DEMO:
        return demo_store[col].get(doc_id)
    snap = _db().collection(col).document(doc_id).get()
    return snap.to_dict() if snap.exists else None

def _set_doc(col: str, doc_id: str, data: dict, merge: bool = True):
    if DEMO:
        existing = demo_store[col].get(doc_id, {}) if merge else {}
        demo_store[col][doc_id] = {**existing, **data}
        return demo_store[col][doc_id]
    _db().collection(col).document(doc_id).set(data, merge=merge)
    return data

# Auth & Role Dependencies 

def require_auth(authorization: str = Header("")) -> dict:
    """Verifies Firebase ID token and returns decoded user info + role."""
    if DEMO:
        return {
            "uid": "demo-user",
            "email": "demo@meditree.app",
            "name": "Demo User",
            "role": "admin",
            "provider_type": None,
        }

    if not authorization.startswith("Bearer "):
        raise HTTPException(401, "Missing Bearer token")

    from firebase_admin import auth
    token = authorization.removeprefix("Bearer ").strip()
    try:
        decoded = auth.verify_id_token(token)
    except Exception:
        raise HTTPException(401, "Invalid or expired token. Please log in again.")

    uid = decoded["uid"]
    email = (decoded.get("email") or "").lower()
    role = decoded.get("role")
    provider_type = decoded.get("provider_type")

    # Auto-promote emails listed in Render's ADMIN_EMAILS env var
    if email in ADMIN_EMAILS and role != "admin":
        auth.set_custom_user_claims(uid, {"role": "admin"})
        role = "admin"
        provider_type = None

    # Fallback to Firestore role if custom claims haven't refreshed on client yet
    if not role:
        user_doc = _get_doc("users", uid)
        if user_doc:
            role = user_doc.get("role", "patient")
            provider_type = user_doc.get("provider_type")
        else:
            role = "patient"
            auth.set_custom_user_claims(uid, {"role": "patient"})

    return {
        "uid": uid,
        "email": email,
        "name": decoded.get("name", ""),
        "phone": decoded.get("phone_number", ""),
        "role": role,
        "provider_type": provider_type,
    }


def require_role(*allowed_roles: str):
    """FastAPI dependency to restrict routes by verified role."""
    def checker(user: dict = Depends(require_auth)) -> dict:
        if user["role"] not in allowed_roles:
            raise HTTPException(403, f"Access denied. Required role: {', '.join(allowed_roles)}")
        return user
    return checker


# Current User & Verified Role

@router.get("/me")
def get_me(user: dict = Depends(require_auth)):
    uid = user["uid"]
    existing = _get_doc("users", uid)

    if not existing:
        user_record = {
            "uid": uid,
            "email": user["email"],
            "name": user["name"],
            "phone": user.get("phone", ""),
            "role": user["role"],
            "provider_type": user.get("provider_type"),
            "created_at": _now(),
        }
        _set_doc("users", uid, user_record, merge=False)
    else:
        user_record = {
            **existing,
            "role": user["role"],
            "provider_type": user.get("provider_type") or existing.get("provider_type"),
        }
        if existing.get("role") != user_record["role"]:
            _set_doc("users", uid, {"role": user_record["role"]}, merge=True)

    # Include provider onboarding/verification status if a profile exists
    provider_profile = _get_doc("provider_profiles", uid)
    return {
        **user_record,
        "provider_status": provider_profile.get("status") if provider_profile else None,
        "provider_profile": provider_profile,
    }
