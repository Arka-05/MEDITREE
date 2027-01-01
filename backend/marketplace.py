import hashlib
import hmac
import io
import os
import re
import time
import uuid
from datetime import datetime, timezone
from typing import Any, Dict, Optional, Tuple, Union
from fastapi import APIRouter, Depends, File, HTTPException, Header, Query, UploadFile
from pydantic import BaseModel, Field, AliasChoices

DEMO = os.getenv("DEMO_MODE") == "1"
ADMIN_EMAILS = {
    e.strip().lower()
    for e in os.getenv("ADMIN_EMAILS", "").split(",")
    if e.strip()
}

# Set PAYMENT_SIGNING_SECRET in Render Environment for persistent HMAC signing
PAYMENT_SIGNING_SECRET = (
    os.getenv("PAYMENT_SIGNING_SECRET")
    or os.getenv("CLOUDINARY_URL")
    or "meditree-sandbox-hmac-dev-key"
)
PLATFORM_FEE_RATE = 0.05  # 5% on marketplace orders; 0% on emergency ambulance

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

VALID_PAYMENT_METHODS = {"upi", "card", "cod"}

MAX_UPLOAD_BYTES = 10 * 1024 * 1024  # 10 MB
ALLOWED_CONTENT_TYPES = {
    "image/jpeg": ("image", "jpg"),
    "image/jpg": ("image", "jpg"),
    "image/png": ("image", "png"),
    "image/webp": ("image", "webp"),
    "application/pdf": ("raw", "pdf"),
}
ALLOWED_EXTENSIONS = {
    ".jpg": ("image", "jpg"),
    ".jpeg": ("image", "jpg"),
    ".png": ("image", "png"),
    ".webp": ("image", "webp"),
    ".pdf": ("raw", "pdf"),
}

router = APIRouter(prefix="/api", tags=["Marketplace"])

# In-memory fallback for DEMO_MODE
demo_store = {
    "users": {},
    "provider_profiles": {},
    "service_listings": {},
    "orders": {},
    "payment_transactions": {},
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


def _delete_doc(col: str, doc_id: str):
    if DEMO:
        demo_store[col].pop(doc_id, None)
        return
    _db().collection(col).document(doc_id).delete()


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


# --- Payment & Settlement Helpers ---

def _parse_amount(raw: Any) -> float:
    if raw is None or raw == "":
        return 0.0
    if isinstance(raw, (int, float)):
        return max(0.0, round(float(raw), 2))
    cleaned = re.sub(r"[^0-9.]", "", str(raw))
    if not cleaned:
        return 0.0
    try:
        return max(0.0, round(float(cleaned), 2))
    except ValueError:
        return 0.0


def _calc_settlement_split(order_type: str, amount_inr: float) -> Tuple[float, float]:
    """0% platform fee on emergency ambulance; 5% on standard marketplace orders."""
    if (order_type or "").strip().lower() == "ambulance" or amount_inr <= 0:
        return 0.0, round(amount_inr, 2)
    platform_fee = round(amount_inr * PLATFORM_FEE_RATE, 2)
    provider_payout = round(amount_inr - platform_fee, 2)
    return platform_fee, provider_payout


def _make_payment_signature(order_id: str, payment_order_id: str, amount_paise: int) -> str:
    payload = f"{order_id}|{payment_order_id}|{amount_paise}".encode("utf-8")
    return hmac.new(
        PAYMENT_SIGNING_SECRET.encode("utf-8"),
        payload,
        hashlib.sha256,
    ).hexdigest()


# --- Cloudinary Helpers (Phase 4 + Auto-Purge) ---

def _cloudinary_configured() -> bool:
    if os.getenv("CLOUDINARY_URL"):
        return True
    return bool(
        os.getenv("CLOUDINARY_CLOUD_NAME")
        and os.getenv("CLOUDINARY_API_KEY")
        and os.getenv("CLOUDINARY_API_SECRET")
    )


def _configure_cloudinary():
    import cloudinary
    if os.getenv("CLOUDINARY_URL"):
        cloudinary.config(secure=True)
    else:
        cloudinary.config(
            cloud_name=os.getenv("CLOUDINARY_CLOUD_NAME"),
            api_key=os.getenv("CLOUDINARY_API_KEY"),
            api_secret=os.getenv("CLOUDINARY_API_SECRET"),
            secure=True,
        )


def _detect_file_type(file: UploadFile) -> Tuple[str, str]:
    ctype = (file.content_type or "").split(";")[0].strip().lower()
    if ctype in ALLOWED_CONTENT_TYPES:
        return ALLOWED_CONTENT_TYPES[ctype]
    fname = (file.filename or "").lower()
    for ext, info in ALLOWED_EXTENSIONS.items():
        if fname.endswith(ext):
            return info
    raise HTTPException(400, "Unsupported file type. Allowed formats: JPG, PNG, WEBP, PDF.")


async def _upload_private_file(file: UploadFile, folder: str, asset_name: str) -> dict:
    resource_type, ext = _detect_file_type(file)
    raw_bytes = await file.read()
    if not raw_bytes:
        raise HTTPException(400, "Uploaded file is empty.")
    if len(raw_bytes) > MAX_UPLOAD_BYTES:
        raise HTTPException(413, "File too large. Maximum allowed size is 10 MB.")

    original_name = os.path.basename(file.filename or f"{asset_name}.{ext}")
    timestamp = _now()

    if DEMO:
        public_id = f"{folder}/{asset_name}.{ext}" if resource_type == "raw" else f"{folder}/{asset_name}"
        return {
            "publicId": public_id,
            "resourceType": resource_type,
            "deliveryType": "authenticated",
            "format": "" if resource_type == "raw" else ext,
            "fileName": original_name,
            "uploadedAt": timestamp,
        }

    if not _cloudinary_configured():
        raise HTTPException(503, "File storage is not configured on the server (missing CLOUDINARY_URL).")

    _configure_cloudinary()
    import cloudinary.uploader

    public_id = f"{folder}/{asset_name}.{ext}" if resource_type == "raw" else f"{folder}/{asset_name}"
    stream = io.BytesIO(raw_bytes)
    stream.name = original_name

    try:
        result = cloudinary.uploader.upload(
            stream,
            public_id=public_id,
            resource_type=resource_type,
            type="authenticated",
            overwrite=True,
            invalidate=True,
        )
    except Exception as exc:
        raise HTTPException(502, f"Cloud upload failed: {str(exc)}")

    actual_res_type = result.get("resource_type", resource_type)
    return {
        "publicId": result["public_id"],
        "resourceType": actual_res_type,
        "deliveryType": "authenticated",
        "format": "" if actual_res_type == "raw" else (result.get("format") or ext),
        "fileName": original_name,
        "uploadedAt": timestamp,
    }


def _destroy_private_file(meta: Optional[dict]) -> bool:
    """Permanently deletes an authenticated asset from Cloudinary and invalidates CDN cache."""
    if not meta or not meta.get("publicId"):
        return False
    if DEMO:
        return True
    if not _cloudinary_configured():
        return False

    _configure_cloudinary()
    import cloudinary.uploader

    try:
        res = cloudinary.uploader.destroy(
            meta["publicId"],
            resource_type=meta.get("resourceType", "image"),
            type=meta.get("deliveryType", "authenticated"),
            invalidate=True,
        )
        return res.get("result") in ("ok", "not found")
    except Exception:
        return False


def _signed_download_url(meta: Optional[dict], expires_in: int = 3600, attachment: bool = False) -> Optional[str]:
    if not meta or not meta.get("publicId"):
        return None
    if DEMO:
        return f"https://demo.meditree.app/files/{meta['publicId']}"
    if not _cloudinary_configured():
        return None

    _configure_cloudinary()
    import cloudinary.utils

    res_type = meta.get("resourceType", "image")
    fmt = "" if res_type == "raw" else (meta.get("format") or "")
    try:
        return cloudinary.utils.private_download_url(
            meta["publicId"],
            fmt,
            resource_type=res_type,
            type=meta.get("deliveryType", "authenticated"),
            expires_at=int(time.time()) + expires_in,
            attachment=attachment,
        )
    except Exception:
        return None


def _serialize_profile(profile: Optional[dict]) -> Optional[dict]:
    if not profile:
        return None
    doc = {**profile}
    kyc_meta = doc.get("kycDocument")
    if kyc_meta:
        doc["kycDocumentUrl"] = _signed_download_url(kyc_meta) or doc.get("kycDocumentUrl")
        doc["kycFileName"] = kyc_meta.get("fileName")
        doc["hasKycDocument"] = True
        doc["kycStatus"] = doc.get("kycStatus") or "uploaded"
    else:
        doc["kycDocumentUrl"] = doc.get("kycDocumentUrl")
        doc["kycFileName"] = None
        doc["hasKycDocument"] = bool(doc.get("kycDocumentUrl"))
        doc["kycStatus"] = doc.get("kycStatus") or ("uploaded" if doc["hasKycDocument"] else "none")
    doc["kycPurgedAt"] = doc.get("kycPurgedAt")
    return doc


def _serialize_order(order: Optional[dict]) -> Optional[dict]:
    if not order:
        return None
    doc = {**order}
    rep_meta = doc.get("reportDocument")
    if rep_meta:
        doc["reportUrl"] = _signed_download_url(rep_meta)
        doc["reportFileName"] = rep_meta.get("fileName")
        doc["hasReport"] = True
    else:
        doc["reportUrl"] = doc.get("reportUrl")
        doc["hasReport"] = bool(doc.get("reportUrl"))

    rx_meta = doc.get("prescriptionDocument")
    if rx_meta:
        doc["prescriptionUrl"] = _signed_download_url(rx_meta)
        doc["prescriptionFileName"] = rx_meta.get("fileName")
        doc["hasPrescription"] = True
    else:
        doc["prescriptionUrl"] = doc.get("prescriptionUrl")
        doc["hasPrescription"] = bool(doc.get("prescriptionUrl"))

    amt = _parse_amount(doc.get("amount"))
    fee, payout = _calc_settlement_split(doc.get("type", ""), amt)
    doc["paymentStatus"] = doc.get("paymentStatus") or "unpaid"
    doc["paymentMethod"] = doc.get("paymentMethod")
    doc["transactionId"] = doc.get("transactionId")
    doc["paidAt"] = doc.get("paidAt")
    doc["refundId"] = doc.get("refundId")
    doc["refundedAt"] = doc.get("refundedAt")
    doc["platformFee"] = doc.get("platformFee") if doc.get("platformFee") is not None else fee
    doc["providerPayout"] = doc.get("providerPayout") if doc.get("providerPayout") is not None else payout
    return doc


# --- 1. Auth & Role Dependencies ---

def require_auth(authorization: str = Header("")) -> dict:
    """Verifies Firebase ID token (with revocation check) and returns decoded user info + verified role."""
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
        decoded = auth.verify_id_token(token, check_revoked=True)
    except auth.UserDisabledError:
        raise HTTPException(403, "This account has been suspended by an administrator.")
    except auth.RevokedIdTokenError:
        raise HTTPException(401, "Session revoked. Please log in again.")
    except Exception:
        raise HTTPException(401, "Invalid or expired token. Please log in again.")

    uid = decoded["uid"]
    email = (decoded.get("email") or "").lower()
    role = decoded.get("role")
    provider_type = decoded.get("provider_type") or decoded.get("providerType")

    if email in ADMIN_EMAILS:
        if role != "admin":
            auth.set_custom_user_claims(uid, {"role": "admin"})
        role = "admin"
        provider_type = None
    else:
        user_doc = _get_doc("users", uid)
        if user_doc and user_doc.get("disabled") is True:
            raise HTTPException(403, "This account has been suspended by an administrator.")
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


class BanUserIn(BaseModel):
    reason: str = Field(
        "Account suspended by administrator.",
        validation_alias=AliasChoices("reason", "banReason", "ban_reason"),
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


class PaymentInitiateIn(BaseModel):
    method: str = Field("upi", validation_alias=AliasChoices("method", "paymentMethod", "payment_method"))


class PaymentVerifyIn(BaseModel):
    paymentOrderId: str = Field(validation_alias=AliasChoices("paymentOrderId", "payment_order_id"))
    signature: str
    method: str = Field("upi", validation_alias=AliasChoices("method", "paymentMethod", "payment_method"))
    payerRef: Optional[str] = Field(None, validation_alias=AliasChoices("payerRef", "payer_ref", "upiId", "upi_id"))
    simulateFailure: bool = Field(False, validation_alias=AliasChoices("simulateFailure", "simulate_failure"))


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
            "disabled": False,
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
            "disabled": bool(existing.get("disabled", False)),
            "createdAt": existing.get("createdAt") or existing.get("created_at") or timestamp,
        }
        if existing.get("role") != user_record["role"] or "createdAt" not in existing:
            _set_doc("users", uid, user_record, merge=True)

    provider_profile = _serialize_profile(_get_doc("provider_profiles", uid))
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

    has_existing_doc = bool(existing.get("kycDocument") or body.kycDocumentUrl or existing.get("kycDocumentUrl"))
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
        "kycDocument": existing.get("kycDocument"),
        "kycStatus": "uploaded" if has_existing_doc else "none",
        "kycPurgedAt": None,
        "status": "pending",
        "submittedAt": _now(),
        "verifiedAt": None,
        "rejectionReason": None,
    }
    saved = _set_doc("provider_profiles", uid, profile, merge=False)
    return _serialize_profile(saved)


@router.get("/providers/me")
def get_my_provider_profile(user: dict = Depends(require_auth)):
    profile = _get_doc("provider_profiles", user["uid"])
    if not profile:
        raise HTTPException(404, "No provider profile submitted yet")
    return _serialize_profile(profile)


@router.post("/providers/me/kyc", status_code=201)
async def upload_provider_kyc(
    file: UploadFile = File(...),
    user: dict = Depends(require_auth),
):
    uid = user["uid"]
    profile = _get_doc("provider_profiles", uid)
    if not profile:
        raise HTTPException(404, "Submit your provider onboarding profile before uploading KYC documents.")

    doc_meta = await _upload_private_file(file, folder="meditree/kyc", asset_name=f"kyc_{uid}")
    updated = _set_doc("provider_profiles", uid, {
        **profile,
        "kycDocument": doc_meta,
        "kycStatus": "uploaded",
        "kycPurgedAt": None,
    }, merge=False)
    return _serialize_profile(updated)


@router.get("/providers/{provider_id}/kyc")
def get_provider_kyc_url(
    provider_id: str,
    download: bool = Query(False, description="Set true to force file download"),
    user: dict = Depends(require_auth),
):
    if user["uid"] != provider_id and user["role"] != "admin":
        raise HTTPException(403, "Only the owning provider or an admin can access KYC documents.")

    profile = _get_doc("provider_profiles", provider_id)
    if not profile:
        raise HTTPException(404, "Provider profile not found.")
    if not profile.get("kycDocument"):
        if profile.get("kycStatus") in ("verified_and_purged", "purged"):
            raise HTTPException(404, "KYC document was permanently purged after verification for security.")
        raise HTTPException(404, "No KYC document uploaded for this provider.")

    meta = profile["kycDocument"]
    url = _signed_download_url(meta, expires_in=900, attachment=download)
    if not url:
        raise HTTPException(503, "Unable to generate secure file link (check CLOUDINARY_URL).")
    return {
        "providerId": provider_id,
        "fileName": meta.get("fileName"),
        "resourceType": meta.get("resourceType"),
        "uploadedAt": meta.get("uploadedAt"),
        "url": url,
        "expiresInSeconds": 900,
    }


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
    orders = [_serialize_order(o) for o in _list_docs("orders") if o.get("providerId") == uid]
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

    timestamp = _now()
    updated = {
        **order,
        "status": new_status,
        "updatedAt": timestamp,
    }
    if body.notes is not None:
        updated["notes"] = body.notes.strip()

    # Mark COD orders as paid when the provider completes fulfillment
    if new_status == "completed" and order.get("paymentStatus") == "cod_pending":
        updated["paymentStatus"] = "paid"
        updated["paidAt"] = timestamp

    # Auto-refund paid orders if rejected by provider
    if new_status == "rejected" and order.get("paymentStatus") == "paid":
        updated["paymentStatus"] = "refunded"
        updated["refundId"] = f"RFND-{uuid.uuid4().hex[:10].upper()}"
        updated["refundedAt"] = timestamp

    saved = _set_doc("orders", order_id, updated, merge=False)
    return _serialize_order(saved)


@router.post("/providers/orders/{order_id}/report", status_code=201)
async def upload_order_report(
    order_id: str,
    file: UploadFile = File(...),
    user: dict = Depends(require_role("provider", "admin")),
):
    order = _get_doc("orders", order_id)
    if not order:
        raise HTTPException(404, "Order not found")
    if order.get("providerId") != user["uid"] and user["role"] != "admin":
        raise HTTPException(403, "You can only upload reports for orders assigned to you.")

    doc_meta = await _upload_private_file(file, folder="meditree/reports", asset_name=f"report_{order_id}")
    updated = _set_doc("orders", order_id, {
        **order,
        "reportDocument": doc_meta,
        "updatedAt": _now(),
    }, merge=False)
    return _serialize_order(updated)


# --- 5. Patient Marketplace, Orders & Sandbox Payments ---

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
    amount: Any = body.amount
    order_type = body.type.strip().lower()

    # Server-side price lock: always enforce authoritative provider & price when serviceId is used
    if body.serviceId:
        listing = _get_doc("service_listings", body.serviceId)
        if not listing or not listing.get("active"):
            raise HTTPException(404, "Selected service listing is unavailable")
        provider_id = listing.get("providerId", "")
        service_title = service_title or listing.get("title", "")
        amount = listing.get("price", "")

    if not provider_id:
        raise HTTPException(400, "providerId (or a valid serviceId) is required")

    amount_num = _parse_amount(amount)
    platform_fee, provider_payout = _calc_settlement_split(order_type, amount_num)

    order_id = uuid.uuid4().hex
    timestamp = _now()
    order = {
        "id": order_id,
        "type": order_type,
        "patientUid": uid,
        "patientName": body.patientName.strip() or user_doc.get("name") or user.get("name") or "Patient",
        "patientPhone": body.patientPhone.strip() or user_doc.get("phone") or user.get("phone") or "",
        "providerId": provider_id,
        "serviceId": body.serviceId or "",
        "serviceTitle": service_title,
        "status": "pending",
        "amount": str(amount) if amount != "" else "0",
        "platformFee": platform_fee,
        "providerPayout": provider_payout,
        "paymentStatus": "unpaid",
        "paymentMethod": None,
        "paymentOrderId": None,
        "transactionId": None,
        "paidAt": None,
        "refundId": None,
        "refundedAt": None,
        "notes": body.notes.strip(),
        "createdAt": timestamp,
        "updatedAt": timestamp,
    }
    saved = _set_doc("orders", order_id, order, merge=False)
    return _serialize_order(saved)


@router.get("/orders/me")
def get_my_orders(user: dict = Depends(require_auth)):
    uid = user["uid"]
    orders = [_serialize_order(o) for o in _list_docs("orders") if o.get("patientUid") == uid]
    return sorted(orders, key=lambda o: o.get("createdAt") or "", reverse=True)


@router.patch("/orders/{order_id}/cancel")
def cancel_my_order(order_id: str, user: dict = Depends(require_auth)):
    order = _get_doc("orders", order_id)
    if not order or order.get("patientUid") != user["uid"]:
        raise HTTPException(404, "Order not found")
    if order.get("status") in ("completed", "cancelled"):
        raise HTTPException(400, f"Cannot cancel an order that is already {order.get('status')}")

    timestamp = _now()
    updates = {
        **order,
        "status": "cancelled",
        "updatedAt": timestamp,
    }

    # Auto-refund sandbox online payments on cancellation
    if order.get("paymentStatus") == "paid":
        refund_id = f"RFND-{uuid.uuid4().hex[:10].upper()}"
        updates["paymentStatus"] = "refunded"
        updates["refundId"] = refund_id
        updates["refundedAt"] = timestamp
        _set_doc("payment_transactions", refund_id, {
            "id": refund_id,
            "orderId": order_id,
            "patientUid": user["uid"],
            "providerId": order.get("providerId", ""),
            "type": "refund",
            "method": order.get("paymentMethod"),
            "amount": _parse_amount(order.get("amount")),
            "status": "refunded",
            "createdAt": timestamp,
        }, merge=False)
    elif order.get("paymentStatus") in ("cod_pending", "pending_verification"):
        updates["paymentStatus"] = "cancelled"

    saved = _set_doc("orders", order_id, updates, merge=False)
    return _serialize_order(saved)


@router.post("/orders/{order_id}/payment/initiate", status_code=201)
def initiate_order_payment(
    order_id: str,
    body: Optional[PaymentInitiateIn] = None,
    user: dict = Depends(require_auth),
):
    order = _get_doc("orders", order_id)
    if not order:
        raise HTTPException(404, "Order not found")
    if order.get("patientUid") != user["uid"] and user["role"] != "admin":
        raise HTTPException(403, "You can only pay for your own orders.")
    if order.get("status") in ("cancelled", "rejected"):
        raise HTTPException(400, f"Cannot pay for a {order.get('status')} order.")
    if order.get("paymentStatus") == "paid":
        raise HTTPException(400, "This order is already paid.")

    method = ((body.method if body else "upi") or "upi").strip().lower()
    if method not in VALID_PAYMENT_METHODS:
        raise HTTPException(400, f"Invalid payment method '{method}'. Allowed: upi, card, cod.")

    amount_inr = _parse_amount(order.get("amount"))
    amount_paise = int(round(amount_inr * 100))
    platform_fee, provider_payout = _calc_settlement_split(order.get("type", ""), amount_inr)

    payment_order_id = f"payord_{uuid.uuid4().hex[:14]}"
    signature = _make_payment_signature(order_id, payment_order_id, amount_paise)
    timestamp = _now()

    _set_doc("orders", order_id, {
        **order,
        "paymentOrderId": payment_order_id,
        "paymentMethod": method,
        "paymentStatus": "pending_verification",
        "platformFee": platform_fee,
        "providerPayout": provider_payout,
        "updatedAt": timestamp,
    }, merge=False)

    return {
        "orderId": order_id,
        "paymentOrderId": payment_order_id,
        "amount": amount_inr,
        "amountPaise": amount_paise,
        "currency": "INR",
        "method": method,
        "signature": signature,
        "platformFee": platform_fee,
        "providerPayout": provider_payout,
        "isZeroCommissionEmergency": (order.get("type") or "").lower() == "ambulance",
        "sandboxMode": True,
        "settlementNote": (
            "Sandbox mode: in production, online payments route through an RBI-regulated "
            "Payment Aggregator escrow account and settle to the verified provider."
        ),
    }


@router.post("/orders/{order_id}/payment/verify")
def verify_order_payment(
    order_id: str,
    body: PaymentVerifyIn,
    user: dict = Depends(require_auth),
):
    order = _get_doc("orders", order_id)
    if not order:
        raise HTTPException(404, "Order not found")
    if order.get("patientUid") != user["uid"] and user["role"] != "admin":
        raise HTTPException(403, "You can only verify payments for your own orders.")
    if order.get("status") in ("cancelled", "rejected"):
        raise HTTPException(400, f"Cannot verify payment for a {order.get('status')} order.")
    if order.get("paymentStatus") == "paid":
        return _serialize_order(order)

    if not order.get("paymentOrderId") or order.get("paymentOrderId") != body.paymentOrderId:
        raise HTTPException(400, "Payment order ID mismatch. Please initiate payment again.")

    method = (body.method or order.get("paymentMethod") or "upi").strip().lower()
    if method not in VALID_PAYMENT_METHODS:
        raise HTTPException(400, f"Invalid payment method '{method}'. Allowed: upi, card, cod.")

    amount_inr = _parse_amount(order.get("amount"))
    amount_paise = int(round(amount_inr * 100))
    expected_sig = _make_payment_signature(order_id, body.paymentOrderId, amount_paise)
    if not hmac.compare_digest(expected_sig, (body.signature or "").strip()):
        raise HTTPException(400, "Invalid payment signature. Verification rejected.")

    timestamp = _now()
    platform_fee, provider_payout = _calc_settlement_split(order.get("type", ""), amount_inr)

    if body.simulateFailure:
        _set_doc("orders", order_id, {
            **order,
            "paymentStatus": "failed",
            "paymentMethod": method,
            "updatedAt": timestamp,
        }, merge=False)
        raise HTTPException(402, "Sandbox payment declined (simulated failure). Please retry or choose another method.")

    if method == "cod":
        tx_id = f"COD-{uuid.uuid4().hex[:10].upper()}"
        new_pay_status = "cod_pending"
        paid_at = None
    else:
        tx_id = f"MTX-{uuid.uuid4().hex[:10].upper()}"
        new_pay_status = "paid"
        paid_at = timestamp

    _set_doc("payment_transactions", tx_id, {
        "id": tx_id,
        "orderId": order_id,
        "paymentOrderId": body.paymentOrderId,
        "patientUid": user["uid"],
        "providerId": order.get("providerId", ""),
        "orderType": order.get("type", ""),
        "type": "charge",
        "method": method,
        "payerRef": (body.payerRef or "").strip() or None,
        "amount": amount_inr,
        "platformFee": platform_fee,
        "providerPayout": provider_payout,
        "status": new_pay_status,
        "sandboxMode": True,
        "createdAt": timestamp,
    }, merge=False)

    saved = _set_doc("orders", order_id, {
        **order,
        "paymentStatus": new_pay_status,
        "paymentMethod": method,
        "transactionId": tx_id,
        "payerRef": (body.payerRef or "").strip() or None,
        "platformFee": platform_fee,
        "providerPayout": provider_payout,
        "paidAt": paid_at,
        "updatedAt": timestamp,
    }, merge=False)
    return _serialize_order(saved)


@router.post("/orders/{order_id}/prescription", status_code=201)
async def upload_order_prescription(
    order_id: str,
    file: UploadFile = File(...),
    user: dict = Depends(require_auth),
):
    order = _get_doc("orders", order_id)
    if not order:
        raise HTTPException(404, "Order not found")
    if order.get("patientUid") != user["uid"] and user["role"] != "admin":
        raise HTTPException(403, "You can only attach prescriptions to your own orders.")

    doc_meta = await _upload_private_file(file, folder="meditree/prescriptions", asset_name=f"rx_{order_id}")
    updated = _set_doc("orders", order_id, {
        **order,
        "prescriptionDocument": doc_meta,
        "updatedAt": _now(),
    }, merge=False)
    return _serialize_order(updated)


@router.get("/orders/{order_id}/report")
def get_order_report_url(
    order_id: str,
    download: bool = Query(False, description="Set true to force file download"),
    user: dict = Depends(require_auth),
):
    order = _get_doc("orders", order_id)
    if not order:
        raise HTTPException(404, "Order not found")
    if (
        user["uid"] not in (order.get("patientUid"), order.get("providerId"))
        and user["role"] != "admin"
    ):
        raise HTTPException(403, "You are not authorized to view this report.")

    meta = order.get("reportDocument")
    if not meta:
        raise HTTPException(404, "No lab report uploaded for this order yet.")

    url = _signed_download_url(meta, expires_in=900, attachment=download)
    if not url:
        raise HTTPException(503, "Unable to generate secure file link (check CLOUDINARY_URL).")
    return {
        "orderId": order_id,
        "fileName": meta.get("fileName"),
        "resourceType": meta.get("resourceType"),
        "uploadedAt": meta.get("uploadedAt"),
        "url": url,
        "expiresInSeconds": 900,
    }


@router.get("/orders/{order_id}/prescription")
def get_order_prescription_url(
    order_id: str,
    download: bool = Query(False, description="Set true to force file download"),
    user: dict = Depends(require_auth),
):
    order = _get_doc("orders", order_id)
    if not order:
        raise HTTPException(404, "Order not found")
    if (
        user["uid"] not in (order.get("patientUid"), order.get("providerId"))
        and user["role"] != "admin"
    ):
        raise HTTPException(403, "You are not authorized to view this prescription.")

    meta = order.get("prescriptionDocument")
    if not meta:
        raise HTTPException(404, "No prescription uploaded for this order.")

    url = _signed_download_url(meta, expires_in=900, attachment=download)
    if not url:
        raise HTTPException(503, "Unable to generate secure file link (check CLOUDINARY_URL).")
    return {
        "orderId": order_id,
        "fileName": meta.get("fileName"),
        "resourceType": meta.get("resourceType"),
        "uploadedAt": meta.get("uploadedAt"),
        "url": url,
        "expiresInSeconds": 900,
    }


# --- 6. Admin Panel Endpoints ---

@router.get("/admin/providers")
def admin_list_providers(
    status: Optional[str] = Query(None, description="Filter by pending, verified, or rejected"),
    admin: dict = Depends(require_role("admin")),
):
    profiles = [_serialize_profile(p) for p in _list_docs("provider_profiles")]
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

    # Auto-purge sensitive KYC document from Cloudinary & Firestore immediately on verification
    had_kyc = bool(profile.get("kycDocument") or profile.get("kycDocumentUrl"))
    if profile.get("kycDocument"):
        _destroy_private_file(profile["kycDocument"])

    updated_profile = _set_doc("provider_profiles", provider_id, {
        **profile,
        "status": "verified",
        "verifiedAt": timestamp,
        "rejectionReason": None,
        "kycDocument": None,
        "kycDocumentUrl": None,
        "kycStatus": "verified_and_purged" if had_kyc else "none",
        "kycPurgedAt": timestamp if had_kyc else profile.get("kycPurgedAt"),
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

    purge_note = " & auto-purged KYC document" if had_kyc else ""
    _write_audit_log(
        actor_uid=admin["uid"],
        action="VERIFY_PROVIDER",
        target_type="provider_profile",
        target_id=provider_id,
        details=f"Verified {profile.get('displayName')} ({profile.get('providerType')}){purge_note}",
    )
    return _serialize_profile(updated_profile)


@router.delete("/admin/providers/{provider_id}/kyc")
def admin_purge_provider_kyc(provider_id: str, admin: dict = Depends(require_role("admin"))):
    profile = _get_doc("provider_profiles", provider_id)
    if not profile:
        raise HTTPException(404, "Provider profile not found")

    if profile.get("kycDocument"):
        _destroy_private_file(profile["kycDocument"])

    timestamp = _now()
    new_kyc_status = "verified_and_purged" if profile.get("status") == "verified" else "purged"
    updated = _set_doc("provider_profiles", provider_id, {
        **profile,
        "kycDocument": None,
        "kycDocumentUrl": None,
        "kycStatus": new_kyc_status,
        "kycPurgedAt": timestamp,
    }, merge=False)

    _write_audit_log(
        actor_uid=admin["uid"],
        action="PURGE_PROVIDER_KYC",
        target_type="provider_profile",
        target_id=provider_id,
        details=f"Manually purged KYC document for {profile.get('displayName')}",
    )
    return _serialize_profile(updated)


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
    return _serialize_profile(updated_profile)


@router.get("/admin/users")
def admin_list_users(admin: dict = Depends(require_role("admin"))):
    users = _list_docs("users")
    return sorted(users, key=lambda u: u.get("createdAt") or "", reverse=True)


@router.post("/admin/users/{user_id}/ban")
def admin_ban_user(
    user_id: str,
    body: Optional[BanUserIn] = None,
    admin: dict = Depends(require_role("admin")),
):
    if user_id == admin["uid"]:
        raise HTTPException(400, "You cannot ban your own admin account.")

    target_user = _get_doc("users", user_id)
    if not target_user:
        raise HTTPException(404, "User not found")

    target_email = (target_user.get("email") or "").lower()
    if target_email in ADMIN_EMAILS:
        raise HTTPException(403, "Remove this email from Render's ADMIN_EMAILS before banning it.")

    reason = (
        body.reason.strip()
        if body and body.reason.strip()
        else "Account suspended by administrator."
    )
    timestamp = _now()

    if not DEMO:
        from firebase_admin import auth
        try:
            auth.update_user(user_id, disabled=True)
            auth.revoke_refresh_tokens(user_id)
        except auth.UserNotFoundError:
            pass

    updated_user = _set_doc("users", user_id, {
        **target_user,
        "disabled": True,
        "banReason": reason,
        "bannedAt": timestamp,
    }, merge=False)

    deactivated_listings = 0
    for listing in _list_docs("service_listings"):
        if listing.get("providerId") == user_id and listing.get("active") is True:
            _set_doc("service_listings", listing["id"], {
                **listing,
                "active": False,
                "updatedAt": timestamp,
            }, merge=False)
            deactivated_listings += 1

    _write_audit_log(
        actor_uid=admin["uid"],
        action="BAN_USER",
        target_type="user",
        target_id=user_id,
        details=f"Banned {target_email or user_id} ({deactivated_listings} listings hidden): {reason}",
    )
    return updated_user


@router.post("/admin/users/{user_id}/unban")
def admin_unban_user(user_id: str, admin: dict = Depends(require_role("admin"))):
    target_user = _get_doc("users", user_id)
    if not target_user:
        raise HTTPException(404, "User not found")

    if not DEMO:
        from firebase_admin import auth
        try:
            auth.update_user(user_id, disabled=False)
        except auth.UserNotFoundError:
            pass

    updated_user = _set_doc("users", user_id, {
        **target_user,
        "disabled": False,
        "banReason": None,
        "bannedAt": None,
    }, merge=False)

    _write_audit_log(
        actor_uid=admin["uid"],
        action="UNBAN_USER",
        target_type="user",
        target_id=user_id,
        details=f"Unbanned {target_user.get('email') or user_id}",
    )
    return updated_user


@router.delete("/admin/users/{user_id}")
def admin_delete_user(user_id: str, admin: dict = Depends(require_role("admin"))):
    if user_id == admin["uid"]:
        raise HTTPException(400, "You cannot delete your own admin account.")

    target_user = _get_doc("users", user_id)
    if not target_user:
        raise HTTPException(404, "User not found")

    target_email = (target_user.get("email") or "").lower()
    if target_email in ADMIN_EMAILS:
        raise HTTPException(403, "Remove this email from Render's ADMIN_EMAILS before deleting it.")

    # Clean up any stored Cloudinary KYC file before deleting profile
    profile = _get_doc("provider_profiles", user_id)
    if profile and profile.get("kycDocument"):
        _destroy_private_file(profile["kycDocument"])

    if not DEMO:
        from firebase_admin import auth
        try:
            auth.delete_user(user_id)
        except auth.UserNotFoundError:
            pass

    _delete_doc("users", user_id)
    _delete_doc("provider_profiles", user_id)

    removed_listings = 0
    for listing in _list_docs("service_listings"):
        if listing.get("providerId") == user_id:
            _delete_doc("service_listings", listing["id"])
            removed_listings += 1

    _write_audit_log(
        actor_uid=admin["uid"],
        action="DELETE_USER",
        target_type="user",
        target_id=user_id,
        details=f"Deleted user {target_email or user_id} ({removed_listings} listings removed)",
    )
    return {
        "deleted": True,
        "uid": user_id,
        "listingsRemoved": removed_listings,
    }


@router.get("/admin/operations")
def admin_operations_summary(admin: dict = Depends(require_role("admin"))):
    users = _list_docs("users")
    providers = _list_docs("provider_profiles")
    listings = _list_docs("service_listings")
    orders = _list_docs("orders")

    orders_by_status: Dict[str, int] = {}
    gross_volume = 0.0
    platform_revenue = 0.0
    provider_payouts = 0.0
    paid_count = 0
    cod_count = 0
    refunded_count = 0

    for o in orders:
        st = o.get("status") or "pending"
        orders_by_status[st] = orders_by_status.get(st, 0) + 1

        pst = o.get("paymentStatus") or "unpaid"
        if pst == "paid":
            paid_count += 1
            amt = _parse_amount(o.get("amount"))
            fee, payout = _calc_settlement_split(o.get("type", ""), amt)
            gross_volume += amt
            platform_revenue += o.get("platformFee") if o.get("platformFee") is not None else fee
            provider_payouts += o.get("providerPayout") if o.get("providerPayout") is not None else payout
        elif pst == "cod_pending":
            cod_count += 1
        elif pst == "refunded":
            refunded_count += 1

    active_orders = [o for o in orders if o.get("status") in ("pending", "accepted", "in_progress", "ready")]
    recent_orders = [
        _serialize_order(o)
        for o in sorted(orders, key=lambda o: o.get("createdAt") or "", reverse=True)[:50]
    ]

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
        "paidOrdersCount": paid_count,
        "codOrdersCount": cod_count,
        "refundedOrdersCount": refunded_count,
        "grossVolumeInr": round(gross_volume, 2),
        "platformRevenueInr": round(platform_revenue, 2),
        "providerPayoutsInr": round(provider_payouts, 2),
        "recentOrders": recent_orders,
    }


@router.get("/admin/audit-logs")
def admin_get_audit_logs(admin: dict = Depends(require_role("admin"))):
    logs = _list_docs("admin_audit_logs")
    return sorted(logs, key=lambda l: l.get("timestamp") or "", reverse=True)
