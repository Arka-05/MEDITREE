from __future__ import annotations

import logging
import re
import uuid
from typing import Any

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile

from ..auth import CurrentUser, get_current_user
from ..config import settings
from ..roles import (
    PROVIDER_ROLES,
    ROLE_LABELS,
    Role,
    parse_role,
)
from ..schemas import validate_email, validate_phone
from ..storage_service import StorageError, storage_service
from ..store import now_iso, store
from ..uploads import (
    ALLOWED_DOCUMENT_TYPE_LABELS,
    ALLOWED_DOCUMENT_TYPES,
    UploadValidationError,
    read_validated_upload,
)

logger = logging.getLogger(__name__)
router = APIRouter()


def _clean(value: str, max_length: int = 300) -> str:
    return " ".join(value.strip().split())[:max_length]


def _public_document(doc: dict[str, Any]) -> dict[str, Any]:
    return {
        "id": doc.get("id"),
        "documentType": doc.get("documentType", "other"),
        "originalName": doc.get("originalName", "document"),
        "contentType": doc.get("contentType", ""),
        "size": doc.get("size", 0),
        "uploadedAt": doc.get("uploadedAt", ""),
    }


def application_response(doc: dict[str, Any]) -> dict[str, Any]:
    documents = [
        _public_document(item)
        for item in doc.get("documents", [])
        if isinstance(item, dict)
    ]
    return {
        "id": doc.get("id"),
        "uid": doc.get("uid", doc.get("id")),
        "providerType": doc.get("providerType"),
        "contactName": doc.get("contactName", ""),
        "businessName": doc.get("businessName", ""),
        "email": doc.get("email", ""),
        "phone": doc.get("phone", ""),
        "address": doc.get("address", ""),
        "registrationNumber": doc.get("registrationNumber", ""),
        "notes": doc.get("notes", ""),
        "status": doc.get("status", "pending"),
        "submittedAt": doc.get("submittedAt", doc.get("createdAt", "")),
        "reviewedAt": doc.get("reviewedAt"),
        "reviewedBy": doc.get("reviewedBy"),
        "rejectionReason": doc.get("rejectionReason"),
        "documents": documents,
    }


def account_response(user: CurrentUser, doc: dict[str, Any] | None = None) -> dict[str, Any]:
    source = doc or user.user_doc or {}
    return {
        "uid": user.uid,
        "email": user.email,
        "role": source.get("role", user.role.value),
        "providerType": source.get("providerType"),
        "providerStatus": source.get("providerStatus", "none"),
        "disabled": bool(source.get("disabled", False)),
    }


def _notification(uid: str, title: str, message: str) -> None:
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


@router.get("/account/me")
def get_account(user: CurrentUser = Depends(get_current_user)):
    user_doc = store.ensure_user_doc(user.uid, user.email)
    return account_response(user, user_doc)


@router.get("/provider/applications/me")
def get_my_application(user: CurrentUser = Depends(get_current_user)):
    user_doc = store.ensure_user_doc(user.uid, user.email)
    application = store.get_doc(("provider_applications", user.uid))
    return {
        "account": account_response(user, user_doc),
        "application": (
            application_response(application) if application else None
        ),
    }


@router.post("/provider/applications", status_code=201)
async def submit_provider_application(
    provider_type: str = Form(...),
    contact_name: str = Form(...),
    business_name: str = Form(...),
    email: str = Form(...),
    phone: str = Form(...),
    address: str = Form(...),
    registration_number: str = Form(...),
    notes: str = Form(""),
    document_types: str = Form(""),
    files: list[UploadFile] = File(...),
    user: CurrentUser = Depends(get_current_user),
):
    try:
        provider_role = Role(provider_type.strip())
    except ValueError:
        raise HTTPException(status_code=422, detail="Invalid provider type.")
    if provider_role not in PROVIDER_ROLES:
        raise HTTPException(status_code=422, detail="Invalid provider type.")

    if user.role == Role.admin:
        raise HTTPException(
            status_code=403,
            detail="Administrator accounts cannot submit provider applications.",
        )
    if user.role in PROVIDER_ROLES:
        raise HTTPException(
            status_code=409, detail="This account is already a provider."
        )

    try:
        contact_name = _clean(contact_name, 120)
        business_name = _clean(business_name, 160)
        email = validate_email(email)
        phone = validate_phone(phone)
        address = _clean(address, 500)
        registration_number = _clean(registration_number, 120)
        notes = _clean(notes, 1000)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc))
    if len(contact_name) < 2:
        raise HTTPException(status_code=422, detail="Contact name is required.")
    if len(business_name) < 2:
        raise HTTPException(status_code=422, detail="Business name is required.")
    if len(address) < 5:
        raise HTTPException(status_code=422, detail="A valid address is required.")
    if len(registration_number) < 3:
        raise HTTPException(
            status_code=422, detail="Registration or licence number is required."
        )
    if not files or len(files) > 5:
        raise HTTPException(
            status_code=422,
            detail="Upload between 1 and 5 verification documents.",
        )

    existing = store.get_doc(("provider_applications", user.uid))
    if existing:
        status = existing.get("status")
        if status == "pending":
            raise HTTPException(
                status_code=409,
                detail="An application is already pending review.",
            )
        if status == "approved":
            raise HTTPException(
                status_code=409, detail="This provider is already approved."
            )
        if status == "suspended":
            raise HTTPException(
                status_code=403, detail="This provider account is suspended."
            )

    raw_types = [
        item.strip().lower() for item in document_types.split(",") if item.strip()
    ]
    if raw_types and len(raw_types) != len(files):
        raise HTTPException(
            status_code=422,
            detail="Document types must match the uploaded documents.",
        )
    resolved_types = []
    for index in range(len(files)):
        doc_type = (
            raw_types[index]
            if index < len(raw_types)
            else "registration_certificate"
        )
        if doc_type not in ALLOWED_DOCUMENT_TYPE_LABELS:
            doc_type = "other"
        resolved_types.append(doc_type)

    validated_files = []
    for upload in files:
        try:
            validated_files.append(
                await read_validated_upload(
                    upload, ALLOWED_DOCUMENT_TYPES, settings.max_upload_bytes
                )
            )
        except UploadValidationError as exc:
            raise HTTPException(status_code=exc.status_code, detail=exc.message)

    uploaded_paths: list[str] = []
    document_records: list[dict[str, Any]] = []
    timestamp = now_iso()
    try:
        for index, validated in enumerate(validated_files):
            doc_id = uuid.uuid4().hex
            object_path = (
                f"provider_documents/{user.uid}/{doc_id}{validated.extension}"
            )
            storage_service.upload_bytes(
                object_path, validated.data, validated.content_type
            )
            uploaded_paths.append(object_path)
            document_records.append(
                {
                    "id": doc_id,
                    "documentType": resolved_types[index],
                    "originalName": validated.original_name,
                    "storagePath": object_path,
                    "contentType": validated.content_type,
                    "size": validated.size,
                    "uploadedAt": timestamp,
                }
            )
    except StorageError:
        for path in uploaded_paths:
            storage_service.delete(path)
        logger.exception(
            "Provider document upload failed for uid=%s", user.uid
        )
        raise HTTPException(
            status_code=500, detail="Unable to securely store uploaded documents."
        )

    previous_paths = []
    if existing and existing.get("status") == "rejected":
        previous_paths = [
            str(item.get("storagePath"))
            for item in existing.get("documents", [])
            if isinstance(item, dict) and item.get("storagePath")
        ]

    application_doc = {
        "uid": user.uid,
        "providerType": provider_role.value,
        "contactName": contact_name,
        "businessName": business_name,
        "email": email,
        "phone": phone,
        "address": address,
        "registrationNumber": registration_number,
        "notes": notes,
        "status": "pending",
        "submittedAt": timestamp,
        "updatedAt": timestamp,
        "reviewedAt": None,
        "reviewedBy": None,
        "rejectionReason": None,
        "documents": document_records,
    }
    saved = store.set_doc(("provider_applications", user.uid), application_doc)
    updated_user_doc = store.update_doc(
        ("users", user.uid),
        {
            "providerType": provider_role.value,
            "providerStatus": "pending",
            "updatedAt": timestamp,
        },
    )
    for path in previous_paths:
        storage_service.delete(path)
    _notification(
        user.uid,
        "Provider application received",
        f"Your {ROLE_LABELS[provider_role]} registration is pending review.",
    )
    return {
        "account": account_response(user, updated_user_doc),
        "application": application_response(saved),
    }
