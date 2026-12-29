from __future__ import annotations

import logging
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Response

from ..auth import CurrentUser, require_roles
from ..config import settings
from ..roles import ROLE_COLLECTIONS, ROLE_LABELS, PROVIDER_ROLES, Role
from ..schemas import RejectRequest, SuspendRequest
from ..storage_service import StorageError, storage_service
from ..store import now_iso, store
from .providers import application_response

logger = logging.getLogger(__name__)
router = APIRouter()
admin_only = require_roles(Role.admin)


def _require_application(uid: str) -> dict[str, Any]:
    app_doc = store.get_doc(("provider_applications", uid))
    if not app_doc:
        raise HTTPException(status_code=404, detail="Provider application not found.")
    return app_doc


def _notify(uid: str, title: str, message: str) -> None:
    store.save(
        uid,
        "notifications",
        {
            "title": title,
            "message": message,
            "read": False,
            "createdAt": now_iso(),
        },
    )


@router.get("/admin/provider-applications")
def list_provider_applications(
    status: str | None = None,
    admin: CurrentUser = Depends(admin_only),
):
    allowed_statuses = {"pending", "approved", "rejected", "suspended"}
    if status and status not in allowed_statuses:
        raise HTTPException(status_code=422, detail="Invalid application status.")
    docs = store.list_docs(("provider_applications",))
    if status:
        docs = [doc for doc in docs if doc.get("status") == status]
    docs.sort(
        key=lambda doc: str(doc.get("submittedAt", doc.get("createdAt", ""))),
        reverse=True,
    )
    return [application_response(doc) for doc in docs]


@router.get("/admin/provider-applications/{uid}/documents/{doc_id}")
def download_provider_document(
    uid: str,
    doc_id: str,
    admin: CurrentUser = Depends(admin_only),
):
    app_doc = _require_application(uid)
    target = None
    for doc in app_doc.get("documents", []):
        if isinstance(doc, dict) and doc.get("id") == doc_id:
            target = doc
            break
    if target is None:
        raise HTTPException(status_code=404, detail="Document not found.")
    try:
        data, content_type = storage_service.read_bytes(
            str(target.get("storagePath", ""))
        )
    except StorageError:
        raise HTTPException(status_code=404, detail="Document file not found.")
    filename = str(target.get("originalName") or "document").replace('"', "")
    return Response(
        content=data,
        media_type=str(target.get("contentType") or content_type),
        headers={
            "Content-Disposition": f'inline; filename="{filename}"',
            "Cache-Control": "private, no-store",
        },
    )


@router.post("/admin/provider-applications/{uid}/approve")
def approve_provider_application(
    uid: str,
    admin: CurrentUser = Depends(admin_only),
):
    app_doc = _require_application(uid)
    if app_doc.get("status") != "pending":
        raise HTTPException(
            status_code=409,
            detail="Only pending applications can be approved.",
        )
    try:
        provider_role = Role(str(app_doc.get("providerType", "")))
    except ValueError:
        raise HTTPException(status_code=422, detail="Invalid provider type.")
    if provider_role not in PROVIDER_ROLES:
        raise HTTPException(status_code=422, detail="Invalid provider type.")

    timestamp = now_iso()
    updated_app = store.update_doc(
        ("provider_applications", uid),
        {
            "status": "approved",
            "reviewedBy": admin.uid,
            "reviewedAt": timestamp,
            "updatedAt": timestamp,
            "rejectionReason": None,
        },
    )
    store.update_doc(
        ("users", uid),
        {
            "role": provider_role.value,
            "providerType": provider_role.value,
            "providerStatus": "approved",
            "updatedAt": timestamp,
        },
    )
    collection = ROLE_COLLECTIONS[provider_role]
    profile = {
        "uid": uid,
        "providerType": provider_role.value,
        "contactName": app_doc.get("contactName", ""),
        "businessName": app_doc.get("businessName", ""),
        "email": app_doc.get("email", ""),
        "phone": app_doc.get("phone", ""),
        "address": app_doc.get("address", ""),
        "registrationNumber": app_doc.get("registrationNumber", ""),
        "verificationStatus": "approved",
        "approvedBy": admin.uid,
        "approvedAt": timestamp,
        "createdAt": app_doc.get("submittedAt", timestamp),
        "updatedAt": timestamp,
    }
    if provider_role == Role.doctor:
        profile.update(
            {
                "specialization": "",
                "qualification": "",
                "experienceYears": 0,
                "consultationFee": 0,
                "bio": "",
                "languages": [],
                "clinicAddress": app_doc.get("address", ""),
                "availableSlots": [],
                "acceptingPatients": True,
            }
        )
    if provider_role == Role.hospital:
        profile.update(
            {
                "hospitalType": "Private",
                "bio": "",
                "facilities": [],
                "specialties": [],
                "totalBeds": 0,
                "availableBeds": 0,
                "emergencyAvailable": False,
                "consultationFee": 0,
                "availableSlots": [],
                "acceptingPatients": True,
            }
        )
    if provider_role == Role.pharmacy:
        profile.update(
            {
                "bio": "",
                "deliveryAvailable": True,
                "deliveryRadiusKm": 5,
                "openingHours": "",
                "acceptingOrders": True,
            }
        )
    if provider_role == Role.nurse:
        profile.update(
            {
                "qualification": "",
                "services": [],
                "experienceYears": 0,
                "dailyRate": 0,
                "bio": "",
                "languages": [],
                "serviceArea": app_doc.get("address", ""),
                "availableSlots": [],
                "acceptingPatients": True,
            }
        )
    store.set_doc((collection, uid), profile)
    if not settings.demo_mode:
        try:
            from firebase_admin import auth as fb_auth

            fb_auth.set_custom_user_claims(
                uid,
                {
                    "role": provider_role.value,
                    "providerType": provider_role.value,
                },
            )
        except Exception:
            logger.exception("Failed to set custom claims for uid=%s", uid)
            raise HTTPException(
                status_code=500,
                detail="Provider was saved but role claims could not be updated.",
            )
    _notify(
        uid,
        "Provider application approved",
        f"Your {ROLE_LABELS[provider_role]} account is verified and approved.",
    )
    return {"application": application_response(updated_app)}


@router.post("/admin/provider-applications/{uid}/reject")
def reject_provider_application(
    uid: str,
    payload: RejectRequest,
    admin: CurrentUser = Depends(admin_only),
):
    app_doc = _require_application(uid)
    if app_doc.get("status") != "pending":
        raise HTTPException(
            status_code=409,
            detail="Only pending applications can be rejected.",
        )
    timestamp = now_iso()
    updated = store.update_doc(
        ("provider_applications", uid),
        {
            "status": "rejected",
            "rejectionReason": payload.reason,
            "reviewedBy": admin.uid,
            "reviewedAt": timestamp,
            "updatedAt": timestamp,
        },
    )
    store.update_doc(
        ("users", uid),
        {
            "providerStatus": "rejected",
            "updatedAt": timestamp,
        },
    )
    _notify(
        uid,
        "Provider application needs changes",
        f"Your provider application was rejected: {payload.reason}",
    )
    return {"application": application_response(updated)}


@router.post("/admin/users/{uid}/suspend")
def suspend_user(
    uid: str,
    payload: SuspendRequest,
    admin: CurrentUser = Depends(admin_only),
):
    if uid == admin.uid:
        raise HTTPException(
            status_code=400, detail="You cannot suspend your own account."
        )
    target = store.get_doc(("users", uid))
    if not target:
        raise HTTPException(status_code=404, detail="User not found.")
    timestamp = now_iso()
    store.update_doc(
        ("users", uid),
        {
            "disabled": True,
            "suspensionReason": payload.reason,
            "suspendedBy": admin.uid,
            "suspendedAt": timestamp,
            "updatedAt": timestamp,
        },
    )
    app_doc = store.get_doc(("provider_applications", uid))
    if app_doc and app_doc.get("status") != "suspended":
        store.update_doc(
            ("provider_applications", uid),
            {"status": "suspended", "updatedAt": timestamp},
        )
    if not settings.demo_mode:
        try:
            from firebase_admin import auth as fb_auth

            fb_auth.update_user(uid, disabled=True)
            fb_auth.revoke_refresh_tokens(uid)
        except Exception:
            logger.exception("Failed to disable Firebase user uid=%s", uid)
            raise HTTPException(
                status_code=500,
                detail="Unable to suspend the Firebase account.",
            )
    _notify(
        uid,
        "Account suspended",
        "Your MediTree account has been suspended. Contact support for help.",
    )
    return {"uid": uid, "disabled": True}
