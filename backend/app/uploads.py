from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import PurePath

from fastapi import UploadFile

ALLOWED_IMAGE_TYPES: dict[str, str] = {
    "image/jpeg": ".jpg",
    "image/png": ".png",
    "image/webp": ".webp",
}

ALLOWED_DOCUMENT_TYPES: dict[str, str] = {
    **ALLOWED_IMAGE_TYPES,
    "application/pdf": ".pdf",
}

ALLOWED_DOCUMENT_TYPE_LABELS = {
    "registration_certificate",
    "licence",
    "license",
    "identity_proof",
    "qualification",
    "other",
}


class UploadValidationError(Exception):
    def __init__(self, message: str, status_code: int = 400) -> None:
        super().__init__(message)
        self.message = message
        self.status_code = status_code


@dataclass(frozen=True)
class ValidatedUpload:
    original_name: str
    content_type: str
    extension: str
    data: bytes
    size: int


def detect_mime(data: bytes) -> str | None:
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if data.startswith(b"%PDF-"):
        return "application/pdf"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    return None


def sanitize_filename(name: str | None, fallback: str = "document") -> str:
    base = PurePath(name or fallback).name
    cleaned = re.sub(r"[^A-Za-z0-9._ -]", "_", base).strip(" ._")
    return (cleaned or fallback)[:120]


async def read_validated_upload(
    file: UploadFile,
    allowed_types: dict[str, str],
    max_bytes: int,
) -> ValidatedUpload:
    data = await file.read(max_bytes + 1)
    if not data:
        raise UploadValidationError("The uploaded file is empty.")
    if len(data) > max_bytes:
        raise UploadValidationError(
            f"File is too large. Maximum size is {max_bytes // (1024 * 1024)} MB.",
            status_code=413,
        )
    detected = detect_mime(data)
    if not detected or detected not in allowed_types:
        allowed = ", ".join(sorted(set(allowed_types.values())))
        raise UploadValidationError(
            f"Unsupported file type. Allowed types: {allowed}."
        )
    return ValidatedUpload(
        original_name=sanitize_filename(file.filename),
        content_type=detected,
        extension=allowed_types[detected],
        data=data,
        size=len(data),
    )
