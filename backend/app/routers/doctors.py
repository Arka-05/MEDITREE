from __future__ import annotations

from typing import Any

from fastapi import APIRouter, Depends, HTTPException

from ..auth import CurrentUser, get_current_user, require_roles
from ..roles import Role
from ..schemas import DoctorAppointmentStatusUpdate, DoctorProfileUpdate
from ..store import now_iso, store

router = APIRouter()
doctor_only = require_roles(Role.doctor)


def _string_list(value: Any) -> list[str]:
    if not isinstance(value, list):
        return []
    return [str(item) for item in value if isinstance(item, (str, int, float))]


def _is_disabled(uid: str) -> bool:
    user_doc = store.get_doc(("users", uid))
    return bool(user_doc and user_doc.get("disabled"))


def _public_doctor(doc: dict[str, Any]) -> dict[str, Any]:
    uid = str(doc.get("uid") or doc.get("id") or "")
    return {
        "uid": uid,
        "name": str(doc.get("contactName") or ""),
        "clinicName": str(doc.get("businessName") or ""),
        "specialization": str(doc.get("specialization") or ""),
        "qualification": str(doc.get("qualification") or ""),
        "experienceYears": int(doc.get("experienceYears") or 0),
        "consultationFee": int(doc.get("consultationFee") or 0),
        "bio": str(doc.get("bio") or ""),
        "languages": _string_list(doc.get("languages")),
        "clinicAddress": str(
            doc.get("clinicAddress") or doc.get("address") or ""
        ),
        "phone": str(doc.get("phone") or ""),
        "availableSlots": _string_list(doc.get("availableSlots")),
        "acceptingPatients": doc.get("acceptingPatients", True) is not False,
        "verified": doc.get("verificationStatus") == "approved",
        "approvedAt": doc.get("approvedAt"),
        "updatedAt": doc.get("updatedAt"),
    }


def _private_doctor(doc: dict[str, Any]) -> dict[str, Any]:
    return {
        **_public_doctor(doc),
        "email": str(doc.get("email") or ""),
        "registrationNumber": str(doc.get("registrationNumber") or ""),
        "verificationStatus": str(doc.get("verificationStatus") or ""),
    }


def _approved_doctor_doc(uid: str) -> dict[str, Any]:
    doc = store.get_doc(("doctors", uid))
    if not doc or doc.get("verificationStatus") != "approved":
        raise HTTPException(
            status_code=403,
            detail="Only approved doctors can access the doctor workspace.",
        )
    if _is_disabled(uid):
        raise HTTPException(status_code=403, detail="Account is suspended.")
    return doc


def _matches_query(doctor: dict[str, Any], query: str) -> bool:
    if not query:
        return True
    needle = query.strip().lower()
    haystack = " ".join(
        [
            str(doctor.get("name", "")),
            str(doctor.get("clinicName", "")),
            str(doctor.get("specialization", "")),
            str(doctor.get("qualification", "")),
            str(doctor.get("bio", "")),
            str(doctor.get("clinicAddress", "")),
            " ".join(str(item) for item in doctor.get("languages", [])),
        ]
    ).lower()
    return needle in haystack


@router.get("/doctors")
def list_doctors(
    q: str = "",
    specialization: str = "",
    _user: CurrentUser = Depends(get_current_user),
):
    doctors: list[dict[str, Any]] = []
    for doc in store.list_docs(("doctors",)):
        if doc.get("verificationStatus") != "approved":
            continue
        uid = str(doc.get("uid") or doc.get("id") or "")
        if not uid or _is_disabled(uid):
            continue
        public = _public_doctor(doc)
        if specialization.strip():
            if (
                public["specialization"].strip().lower()
                != specialization.strip().lower()
            ):
                continue
        if not _matches_query(public, q):
            continue
        doctors.append(public)

    doctors.sort(
        key=lambda item: (
            str(item.get("name", "")).lower(),
            str(item.get("clinicName", "")).lower(),
        )
    )
    specialization_values: set[str] = set()
    for doc in store.list_docs(("doctors",)):
        if doc.get("verificationStatus") != "approved":
            continue
        uid = str(doc.get("uid") or doc.get("id") or "")
        if not uid or _is_disabled(uid):
            continue
        value = str(doc.get("specialization") or "").strip()
        if value:
            specialization_values.add(value)
    specializations = sorted(specialization_values, key=str.lower)
    return {"doctors": doctors, "specializations": specializations}


@router.get("/doctors/{uid}")
def get_doctor(
    uid: str,
    _user: CurrentUser = Depends(get_current_user),
):
    doc = store.get_doc(("doctors", uid))
    if (
        not doc
        or doc.get("verificationStatus") != "approved"
        or _is_disabled(uid)
    ):
        raise HTTPException(status_code=404, detail="Doctor not found.")
    return _public_doctor(doc)


@router.get("/provider/doctor/profile")
def get_my_doctor_profile(
    user: CurrentUser = Depends(doctor_only),
):
    return _private_doctor(_approved_doctor_doc(user.uid))


@router.put("/provider/doctor/profile")
def update_my_doctor_profile(
    payload: DoctorProfileUpdate,
    user: CurrentUser = Depends(doctor_only),
):
    _approved_doctor_doc(user.uid)
    timestamp = now_iso()
    updated = store.update_doc(
        ("doctors", user.uid),
        {
            "contactName": payload.name,
            "businessName": payload.clinicName,
            "specialization": payload.specialization,
            "qualification": payload.qualification,
            "experienceYears": payload.experienceYears,
            "consultationFee": payload.consultationFee,
            "bio": payload.bio,
            "languages": payload.languages,
            "clinicAddress": payload.clinicAddress,
            "availableSlots": payload.availableSlots,
            "acceptingPatients": payload.acceptingPatients,
            "updatedAt": timestamp,
        },
    )
    return _private_doctor(updated)


def _appointment_response(
    index_doc: dict[str, Any],
    *,
    include_patient: bool = True,
) -> dict[str, Any]:
    patient_uid = str(index_doc.get("patientUid") or "")
    patient_profile: dict[str, Any] = {}
    if include_patient and patient_uid:
        patient_profile = (
            store.get_doc(("users", patient_uid, "profile", "me")) or {}
        )
    return {
        "id": str(index_doc.get("appointmentId") or index_doc.get("id") or ""),
        "patientUid": patient_uid,
        "patientName": str(patient_profile.get("name") or ""),
        "patientPhone": str(patient_profile.get("phone") or ""),
        "patientAddress": str(patient_profile.get("address") or ""),
        "providerId": str(index_doc.get("providerId") or ""),
        "service": str(index_doc.get("service") or "doctors"),
        "title": str(index_doc.get("title") or ""),
        "subtitle": str(index_doc.get("subtitle") or ""),
        "date": str(index_doc.get("date") or ""),
        "time": str(index_doc.get("time") or ""),
        "location": str(index_doc.get("location") or ""),
        "price": str(index_doc.get("price") or ""),
        "status": str(index_doc.get("status") or "upcoming"),
        "createdAt": index_doc.get("createdAt"),
        "updatedAt": index_doc.get("updatedAt"),
    }


@router.get("/provider/doctor/appointments")
def list_doctor_appointments(
    status: str = "",
    user: CurrentUser = Depends(doctor_only),
):
    _approved_doctor_doc(user.uid)
    if status and status not in {"upcoming", "completed", "cancelled"}:
        raise HTTPException(status_code=422, detail="Invalid appointment status.")
    docs = store.list_docs(("doctor_appointments", user.uid, "appointments"))
    if status:
        docs = [doc for doc in docs if doc.get("status") == status]
    docs.sort(
        key=lambda doc: str(doc.get("createdAt", "")), reverse=True
    )
    return [_appointment_response(doc) for doc in docs]


@router.patch("/provider/doctor/appointments/{appointment_id}/status")
def update_doctor_appointment_status(
    appointment_id: str,
    payload: DoctorAppointmentStatusUpdate,
    user: CurrentUser = Depends(doctor_only),
):
    _approved_doctor_doc(user.uid)
    index_path = (
        "doctor_appointments",
        user.uid,
        "appointments",
        appointment_id,
    )
    index_doc = store.get_doc(index_path)
    if not index_doc:
        raise HTTPException(status_code=404, detail="Appointment not found.")
    if index_doc.get("status") != "upcoming":
        raise HTTPException(
            status_code=409,
            detail="Only upcoming appointments can be updated.",
        )
    timestamp = now_iso()
    updated_index = store.update_doc(
        index_path,
        {"status": payload.status, "updatedAt": timestamp},
    )
    patient_uid = str(index_doc.get("patientUid") or "")
    if patient_uid:
        patient_path = ("users", patient_uid, "appointments", appointment_id)
        if store.get_doc(patient_path):
            store.update_doc(
                patient_path,
                {"status": payload.status, "updatedAt": timestamp},
            )
        title = (
            "Appointment completed"
            if payload.status == "completed"
            else "Appointment cancelled by doctor"
        )
        message = (
            f"Your {index_doc.get('title', 'doctor')} appointment on "
            f"{index_doc.get('date', '')} at {index_doc.get('time', '')} "
            f"was marked {payload.status}."
        )
        store.save(
            patient_uid,
            "notifications",
            {
                "title": title,
                "message": message,
                "read": False,
                "createdAt": timestamp,
            },
        )
    return _appointment_response(updated_index)
