import os
import uuid
from datetime import datetime, timezone
from typing import Any, Dict, Optional, Union
from fastapi import APIRouter, Depends, HTTPException, Header, Query
from pydantic import BaseModel, Field, AliasChoices

DEMO = os.getenv("DEMO_MODE") == "1"
ADMIN_EMAILS = {
    e.strip().lower()
    for e in os.getenv("ADMIN_EMAILS", "").split(",")
    if e.strip()
}

VALID_PROVIDER_TYPES = {
    "doctor",
    "hospital",
    "pharmacy",
    "ambulance_owner",
    "nurse",
    "diagnostic_centre",
}

VALID_ORDER_STATUSES = {
    "pending",
    "accepted",
    "in_progress",
    "ready",
    "completed",
    "cancelled",
    "rejected",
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
        merged = {**existing, **data}
        demo_store[col][doc_id] = merged
        return merged
    _db().collection(col).document(doc_id).set(data, merge=merge)
    if merge:
        return _get_doc(col, doc_id) or data
    return data


def _list_docs(col: str) -> list:
    if DEMO:
        return list(demo_store[col].values())
    return [d.to_dict() for d in _db().collection(col).stream()]


def _write_audit_log(
    actor_uid: str,
    action: str,
    target_type: str,
    target_id: str,
    details: str,
):
    log_id = uuid.uuid4().hex
    entry = {
        "id": log_id,
        "actorUid": actor_uid,
        "action": action,
        "targetType": target_type,
        "targetId": target_id,
        "timestamp": _now(),
        "details": details,
    }
    return _set_doc("admin_audit_logs", log_id, entry, merge=False)


def _validate_provider_type(raw: str) -> str:
    pt = (raw or "").strip().lower()
    if pt not in VALID_PROVIDER_TYPES:
        raise HTTPException(
            400,
            f"Invalid providerType '{raw}'. Must be one of: {', '.join(sorted(VALID_PROVIDER_TYPES))}",
        )
    return pt


# --- 1. Auth & Role Dependencies ---

def require_auth(authorization: str = Header("")) -> dict:
    """Verifies Firebase ID token and returns decoded user info + verified role."""
    if DEMO:
        return {
            "uid": "demo-user",
            "email": "demo@meditree.app",
            "name": "Demo User",
            "phone": "",
            "role": "admin",
            "providerType": None,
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
    provider_type = decoded.get("provider_type") or decoded.get("providerType")

    # Auto-promote emails listed in Render's ADMIN_EMAILS env var
    if email in ADMIN_EMAILS:
        if role != "admin":
            auth.set_custom_user_claims(uid, {"role": "admin"})
        role = "admin"
        provider_type = None
    else:
        # Check Firestore so newly verified providers work immediately before token refresh
        user_doc = _get_doc("users", uid)
        if user_doc and user_doc.get("role"):
            role = user_doc["role"]
            provider_type = user_doc.get("providerType") or user_doc.get("provider_type") or provider_type
        elif not role:
            role = "patient"
            auth.set_custom_user_claims(uid, {"role": "patient"})

    return {
        "uid": uid,
        "email": email,
        "name": decoded.get("name", ""),
        "phone": decoded.get("phone_number", ""),
        "role": role,
        "providerType": provider_type,
    }


def require_role(*allowed_roles: str):
    """FastAPI dependency to restrict routes by verified role."""
    def checker(user: dict = Depends(require_auth)) -> dict:
        if user["role"] not in allowed_roles:
            raise HTTPException(403, f"Access denied. Required role: {', '.join(allowed_roles)}")
        return user
    return checker


# --- 2. Pydantic Input Models (Accept camelCase or snake_case) ---

class ProviderProfileIn(BaseModel):
    providerType: str = Field(validation_alias=AliasChoices("providerType", "provider_type"))
    displayName: str = Field(validation_alias=AliasChoices("displayName", "display_name"))
    ownerName: str = Field("", validation_alias=AliasChoices("ownerName", "owner_name"))
    phone: str
    address: str = ""
    licenseNumber: str = Field("", validation_alias=AliasChoices("licenseNumber", "license_number"))
    kycDocumentUrl: Optional[str] = Field(None, validation_alias=AliasChoices("kycDocumentUrl", "kyc_document_url"))


class RejectProviderIn(BaseModel):
    rejectionReason: str = Field(
        "Verification requirements not met.",
        validation_alias=AliasChoices("rejectionReason", "rejection_reason", "reason"),
    )


class ServiceListingCreate(BaseModel):
    providerType: Optional[str] = Field(None, validation_alias=AliasChoices("providerType", "provider_type"))
    title: str
    description: str = ""
    price: Union[str, int, float] = ""
    active: bool = Field(True, validation_alias=AliasChoices("active", "is_active", "isActive"))
    metadata: Dict[str, Any] = Field(default_factory=dict)


class ServiceListingUpdate(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    price: Optional[Union[str, int, float]] = None
    active: Optional[bool] = Field(None, validation_alias=AliasChoices("active", "is_active", "isActive"))
    metadata: Optional[Dict[str, Any]] = None


class OrderCreate(BaseModel):
    type: str = Field("appointment", validation_alias=AliasChoices("type", "order_type", "orderType"))
    providerId: str = Field("", validation_alias=AliasChoices("providerId", "provider_id"))
    serviceId: Optional[str] = Field(None, validation_alias=AliasChoices("serviceId", "service_id"))
    serviceTitle: str = Field("", validation_alias=AliasChoices("serviceTitle", "service_title", "title"))
    patientName: str = Field("", validation_alias=AliasChoices("patientName", "patient_name"))
    patientPhone: str = Field("", validation_alias=AliasChoices("patientPhone", "patient_phone", "phone"))
    amount: Union[str, int, float] = ""
    notes: str = ""


class OrderStatusUpdate(BaseModel):
    status: str
    notes: Optional[str] = None


# --- 3. Auth & Current User ---

@router.get("/me")
def get_me(user: dict = Depends(require_auth)):
    uid = user["uid"]
    existing = _get_doc("users", uid)
    timestamp = _now()

    if not existing:
        user_record = {
            "uid": uid,
            "email": user["email"],
            "name": user["name"],
            "phone": user.get("phone", ""),
            "role": user["role"],
            "providerType": user.get("providerType"),
            "createdAt": timestamp,
        }
        _set_doc("users", uid, user_record, merge=False)
    else:
        user_record = {
            "uid": uid,
            "email": existing.get("email") or user["email"],
            "name": existing.get("name") or user["name"],
            "phone": existing.get("phone") or user.get("phone", ""),
            "role": user["role"],
            "providerType": user.get("providerType") or existing.get("providerType") or existing.get("provider_type"),
            "createdAt": existing.get("createdAt") or existing.get("created_at") or timestamp,
        }
        if existing.get("role") != user_record["role"] or "createdAt" not in existing:
            _set_doc("users", uid, user_record, merge=True)

    provider_profile = _get_doc("provider_profiles", uid)
    return {
        **user_record,
        "providerStatus": provider_profile.get("status") if provider_profile else None,
        "providerProfile": provider_profile,
    }


# --- 4. Provider Portal Endpoints ---

@router.post("/providers/me", status_code=201)
def submit_provider_profile(body: ProviderProfileIn, user: dict = Depends(require_auth)):
    uid = user["uid"]
    provider_type = _validate_provider_type(body.providerType)
    existing = _get_doc("provider_profiles", uid) or {}
    user_doc = _get_doc("users", uid) or {}

    owner_name = (
        body.ownerName.strip()
        or user.get("name")
        or user_doc.get("name")
        or body.displayName.strip()
    )

    profile = {
        "id": uid,
        "ownerUid": uid,
        "ownerEmail": user.get("email", ""),
        "ownerName": owner_name,
        "providerType": provider_type,
        "displayName": body.displayName.strip(),
        "phone": body.phone.strip(),
        "address": body.address.strip(),
        "licenseNumber": body.licenseNumber.strip(),
        "kycDocumentUrl": body.kycDocumentUrl or existing.get("kycDocumentUrl"),
        "status": "pending",  # Always reset to pending on new submission
        "submittedAt": _now(),
        "verifiedAt": None,
        "rejectionReason": None,
    }
    return _set_doc("provider_profiles", uid, profile, merge=False)


@router.get("/providers/me")
def get_my_provider_profile(user: dict = Depends(require_auth)):
    profile = _get_doc("provider_profiles", user["uid"])
    if not profile:
        raise HTTPException(404, "No provider profile submitted yet")
    return profile


@router.get("/providers/listings")
def get_provider_listings(user: dict = Depends(require_role("provider", "admin"))):
    uid = user["uid"]
    listings = [l for l in _list_docs("service_listings") if l.get("providerId") == uid]
    return sorted(listings, key=lambda l: l.get("createdAt") or "", reverse=True)


@router.post("/providers/listings", status_code=201)
def create_provider_listing(body: ServiceListingCreate, user: dict = Depends(require_role("provider", "admin"))):
    uid = user["uid"]
    profile = _get_doc("provider_profiles", uid)
    if user["role"] != "admin" and (not profile or profile.get("status") != "verified"):
        raise HTTPException(403, "Your provider profile must be verified before adding listings.")

    raw_type = body.providerType or (profile.get("providerType") if profile else None) or user.get("providerType") or ""
    provider_type = _validate_provider_type(raw_type)

    listing_id = uuid.uuid4().hex
    timestamp = _now()
    listing = {
        "id": listing_id,
        "providerId": uid,
        "providerType": provider_type,
        "title": body.title.strip(),
        "description": body.description.strip(),
        "price": str(body.price),
        "active": body.active,
        "metadata": body.metadata or {},
        "createdAt": timestamp,
        "updatedAt": timestamp,
    }
    return _set_doc("service_listings", listing_id, listing, merge=False)


@router.patch("/providers/listings/{listing_id}")
def update_provider_listing(
    listing_id: str,
    body: ServiceListingUpdate,
    user: dict = Depends(require_role("provider", "admin")),
):
    listing = _get_doc("service_listings", listing_id)
    if not listing:
        raise HTTPException(404, "Listing not found")
    if listing.get("providerId") != user["uid"] and user["role"] != "admin":
        raise HTTPException(403, "You can only edit your own listings")

    updates = {"updatedAt": _now()}
    if body.title is not None:
        updates["title"] = body.title.strip()
    if body.description is not None:
        updates["description"] = body.description.strip()
    if body.price is not None:
        updates["price"] = str(body.price)
    if body.active is not None:
        updates["active"] = body.active
    if body.metadata is not None:
        updates["metadata"] = body.metadata

    return _set_doc("service_listings", listing_id, {**listing, **updates}, merge=False)


@router.get("/providers/orders")
def get_provider_orders(user: dict = Depends(require_role("provider", "admin"))):
    uid = user["uid"]
    orders = [o for o in _list_docs("orders") if o.get("providerId") == uid]
    return sorted(orders, key=lambda o: o.get("createdAt") or "", reverse=True)


@router.patch("/providers/orders/{order_id}/status")
def update_provider_order_status(
    order_id: str,
    body: OrderStatusUpdate,
    user: dict = Depends(require_role("provider", "admin")),
):
    order = _get_doc("orders", order_id)
    if not order:
        raise HTTPException(404, "Order not found")
    if order.get("providerId") != user["uid"] and user["role"] != "admin":
        raise HTTPException(403, "You can only update orders assigned to you")

    new_status = body.status.strip().lower()
    if new_status not in VALID_ORDER_STATUSES:
        raise HTTPException(
            400,
            f"Invalid status '{body.status}'. Allowed: {', '.join(sorted(VALID_ORDER_STATUSES))}",
        )

    updated = {
        **order,
        "status": new_status,
        "updatedAt": _now(),
    }
    if body.notes is not None:
        updated["notes"] = body.notes.strip()

    return _set_doc("orders", order_id, updated, merge=False)


# --- 5. Patient Marketplace & Orders Endpoints ---

@router.get("/marketplace/listings")
def browse_marketplace_listings(
    type: Optional[str] = Query(None, description="Filter by providerType (e.g. doctor, pharmacy, diagnostic_centre)"),
    user: dict = Depends(require_auth),
):
    verified_ids = {
        p["id"]
        for p in _list_docs("provider_profiles")
        if p.get("status") == "verified"
    }
    listings = [
        l for l in _list_docs("service_listings")
        if l.get("active") is True and l.get("providerId") in verified_ids
    ]
    if type:
        target = _validate_provider_type(type)
        listings = [l for l in listings if l.get("providerType") == target]

    return sorted(listings, key=lambda l: l.get("createdAt") or "", reverse=True)


@router.post("/orders", status_code=201)
def create_order(body: OrderCreate, user: dict = Depends(require_auth)):
    uid = user["uid"]
    user_doc = _get_doc("users", uid) or {}

    provider_id = body.providerId.strip()
    service_title = body.serviceTitle.strip()
    amount = body.amount

    # Auto-fill missing details if a valid serviceId was passed
    if body.serviceId:
        listing = _get_doc("service_listings", body.serviceId)
        if not listing or not listing.get("active"):
            raise HTTPException(404, "Selected service listing is unavailable")
        provider_id = provider_id or listing.get("providerId", "")
        service_title = service_title or listing.get("title", "")
        if amount == "":
            amount = listing.get("price", "")

    if not provider_id:
        raise HTTPException(400, "providerId (or a valid serviceId) is required")

    order_id = uuid.uuid4().hex
    timestamp = _now()
    order = {
        "id": order_id,
        "type": body.type.strip().lower(),
        "patientUid": uid,
        "patientName": body.patientName.strip() or user_doc.get("name") or user.get("name") or "Patient",
        "patientPhone": body.patientPhone.strip() or user_doc.get("phone") or user.get("phone") or "",
        "providerId": provider_id,
        "serviceId": body.serviceId or "",
        "serviceTitle": service_title,
        "status": "pending",
        "amount": str(amount) if amount != "" else "",
        "notes": body.notes.strip(),
        "createdAt": timestamp,
        "updatedAt": timestamp,
    }
    return _set_doc("orders", order_id, order, merge=False)


@router.get("/orders/me")
def get_my_orders(user: dict = Depends(require_auth)):
    uid = user["uid"]
    orders = [o for o in _list_docs("orders") if o.get("patientUid") == uid]
    return sorted(orders, key=lambda o: o.get("createdAt") or "", reverse=True)


@router.patch("/orders/{order_id}/cancel")
def cancel_my_order(order_id: str, user: dict = Depends(require_auth)):
    order = _get_doc("orders", order_id)
    if not order or order.get("patientUid") != user["uid"]:
        raise HTTPException(404, "Order not found")
    if order.get("status") in ("completed", "cancelled"):
        raise HTTPException(400, f"Cannot cancel an order that is already {order.get('status')}")

    return _set_doc("orders", order_id, {
        **order,
        "status": "cancelled",
        "updatedAt": _now(),
    }, merge=False)


# --- 6. Admin Panel Endpoints ---

@router.get("/admin/providers")
def admin_list_providers(
    status: Optional[str] = Query(None, description="Filter by pending, verified, or rejected"),
    admin: dict = Depends(require_role("admin")),
):
    profiles = _list_docs("provider_profiles")
    if status:
        target = status.strip().lower()
        profiles = [p for p in profiles if (p.get("status") or "").lower() == target]
    return sorted(profiles, key=lambda p: p.get("submittedAt") or "", reverse=True)


@router.post("/admin/providers/{provider_id}/verify")
def admin_verify_provider(provider_id: str, admin: dict = Depends(require_role("admin"))):
    profile = _get_doc("provider_profiles", provider_id)
    if not profile:
        raise HTTPException(404, "Provider profile not found")

    timestamp = _now()
    updated_profile = _set_doc("provider_profiles", provider_id, {
        **profile,
        "status": "verified",
        "verifiedAt": timestamp,
        "rejectionReason": None,
    }, merge=False)

    # Update role to "provider" (skip downgrading if the target account is an admin)
    owner_email = (profile.get("ownerEmail") or "").lower()
    target_user = _get_doc("users", provider_id) or {}
    is_target_admin = owner_email in ADMIN_EMAILS or target_user.get("role") == "admin"

    if not is_target_admin:
        _set_doc("users", provider_id, {
            "uid": provider_id,
            "email": owner_email or target_user.get("email", ""),
            "name": target_user.get("name") or profile.get("ownerName") or profile.get("displayName", ""),
            "phone": target_user.get("phone") or profile.get("phone", ""),
            "role": "provider",
            "providerType": profile["providerType"],
            "createdAt": target_user.get("createdAt") or timestamp,
        }, merge=True)

        if not DEMO:
            from firebase_admin import auth
            try:
                auth.set_custom_user_claims(provider_id, {
                    "role": "provider",
                    "provider_type": profile["providerType"],
                })
            except auth.UserNotFoundError:
                pass

    _write_audit_log(
        actor_uid=admin["uid"],
        action="VERIFY_PROVIDER",
        target_type="provider_profile",
        target_id=provider_id,
        details=f"Verified {profile.get('displayName')} ({profile.get('providerType')})",
    )
    return updated_profile


@router.post("/admin/providers/{provider_id}/reject")
def admin_reject_provider(
    provider_id: str,
    body: Optional[RejectProviderIn] = None,
    admin: dict = Depends(require_role("admin")),
):
    profile = _get_doc("provider_profiles", provider_id)
    if not profile:
        raise HTTPException(404, "Provider profile not found")

    reason = (
        body.rejectionReason.strip()
        if body and body.rejectionReason.strip()
        else "Verification requirements not met."
    )
    updated_profile = _set_doc("provider_profiles", provider_id, {
        **profile,
        "status": "rejected",
        "verifiedAt": None,
        "rejectionReason": reason,
    }, merge=False)

    _write_audit_log(
        actor_uid=admin["uid"],
        action="REJECT_PROVIDER",
        target_type="provider_profile",
        target_id=provider_id,
        details=f"Rejected {profile.get('displayName')}: {reason}",
    )
    return updated_profile


@router.get("/admin/users")
def admin_list_users(admin: dict = Depends(require_role("admin"))):
    users = _list_docs("users")
    return sorted(users, key=lambda u: u.get("createdAt") or "", reverse=True)


@router.get("/admin/operations")
def admin_operations_summary(admin: dict = Depends(require_role("admin"))):
    users = _list_docs("users")
    providers = _list_docs("provider_profiles")
    listings = _list_docs("service_listings")
    orders = _list_docs("orders")

    orders_by_status: Dict[str, int] = {}
    for o in orders:
        st = o.get("status") or "pending"
        orders_by_status[st] = orders_by_status.get(st, 0) + 1

    active_orders = [o for o in orders if o.get("status") in ("pending", "accepted", "in_progress", "ready")]
    recent_orders = sorted(orders, key=lambda o: o.get("createdAt") or "", reverse=True)[:50]

    return {
        "totalUsers": len(users),
        "totalProviders": len(providers),
        "pendingProviders": sum(1 for p in providers if p.get("status") == "pending"),
        "verifiedProviders": sum(1 for p in providers if p.get("status") == "verified"),
        "rejectedProviders": sum(1 for p in providers if p.get("status") == "rejected"),
        "totalListings": len(listings),
        "activeListings": sum(1 for l in listings if l.get("active") is True),
        "totalOrders": len(orders),
        "activeOrdersCount": len(active_orders),
        "ordersByStatus": orders_by_status,
        "recentOrders": recent_orders,
    }


@router.get("/admin/audit-logs")
def admin_get_audit_logs(admin: dict = Depends(require_role("admin"))):
    logs = _list_docs("admin_audit_logs")
    return sorted(logs, key=lambda l: l.get("timestamp") or "", reverse=True)
