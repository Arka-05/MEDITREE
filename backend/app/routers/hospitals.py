from __future__ import annotations

from typing import Any

from fastapi import APIRouter, Depends, HTTPException

from ..auth import CurrentUser, get_current_user, require_roles
from ..roles import Role
from ..schemas import HospitalAppointmentStatusUpdate, HospitalProfileUpdate
from ..store import now_iso, store

router = APIRouter()
hospital_only = require_roles(Role.hospital)

HOSPITAL_TYPES = ["Clinic", "Government", "Private", "Trust"]


def _string_list(value: Any) -> list[str]:
    if not isinstance(value, list):
        return []
    return [str(item) for item in value if isinstance(item, (str, int, float))]


def _is_disabled(uid: str) -> bool:
    user_doc = store.get_doc(("users", uid))
    return bool(user_doc and user_doc.get("disabled"))


def _approved_hospital_doc(uid: str) -> dict[str, Any]:
    doc = store.get_doc(("hospitals", uid))
    if not doc or doc.get("verificationStatus") != "approved":
        raise HTTPException(
            status_code=403,
            detail="Only approved hospitals can access the hospital workspace.",
        )
    if _is_disabled(uid):
        raise HTTPException(status_code=403, detail="Account is suspended.")
    return doc


def _public_hospital(doc: dict[str, Any]) -> dict[str, Any]:
    uid = str(doc.get("uid") or doc.get("id") or "")
    hospital_type = str(doc.get("hospitalType") or "Private")
    if hospital_type not in HOSPITAL_TYPES:
        hospital_type = "Private"
    total_beds = int(doc.get("totalBeds") or 0)
    available_beds = int(doc.get("availableBeds") or 0)
    if available_beds > total_beds:
        available_beds = total_beds
    return {
        "uid": uid,
        "name": str(doc.get("businessName") or doc.get("name") or ""),
        "hospitalType": hospital_type,
        "phone": str(doc.get("phone") or ""),
        "address": str(doc.get("address") or ""),
        "bio": str(doc.get("bio") or ""),
        "facilities": _string_list(doc.get("facilities")),
        "specialties": _string_list(doc.get("specialties")),
        "totalBeds": total_beds,
        "availableBeds": max(0, available_beds),
        "emergencyAvailable": doc.get("emergencyAvailable") is True,
        "consultationFee": int(doc.get("consultationFee") or 0),
        "availableSlots": _string_list(doc.get("availableSlots")),
        "acceptingPatients": doc.get("acceptingPatients", True) is not False,
        "verified": doc.get("verificationStatus") == "approved",
        "approvedAt": doc.get("approvedAt"),
        "updatedAt": doc.get("updatedAt"),
    }


def _private_hospital(doc: dict[str, Any]) -> dict[str, Any]:
    return {
        **_public_hospital(doc),
        "contactName": str(doc.get("contactName") or ""),
        "email": str(doc.get("email") or ""),
        "registrationNumber": str(doc.get("registrationNumber") or ""),
        "verificationStatus": str(doc.get("verificationStatus") or ""),
    }


def _matches_query(hospital: dict[str, Any], query: str) -> bool:
    if not query:
        return True
    needle = query.strip().lower()
    if not needle:
        return True
    haystack = " ".join(
        [
            str(hospital.get("name", "")),
            str(hospital.get("hospitalType", "")),
            str(hospital.get("address", "")),
            str(hospital.get("bio", "")),
            " ".join(str(item) for item in hospital.get("facilities", [])),
            " ".join(str(item) for item in hospital.get("specialties", [])),
        ]
    ).lower()
    return needle in haystack


@router.get("/hospitals")
def list_hospitals(
    q: str = "",
    hospitalType: str = "",
    _user: CurrentUser = Depends(get_current_user),
):
    type_filter = hospitalType.strip().lower()
    hospitals: list[dict[str, Any]] = []
    type_values: set[str] = set()
    for doc in store.list_docs(("hospitals",)):
        if doc.get("verificationStatus") != "approved":
            continue
        uid = str(doc.get("uid") or doc.get("id") or "")
        if not uid or _is_disabled(uid):
            continue
        public = _public_hospital(doc)
        type_values.add(public["hospitalType"])
        if type_filter and public["hospitalType"].lower() != type_filter:
            continue
        if not _matches_query(public, q):
            continue
        hospitals.append(public)

    hospitals.sort(
        key=lambda item: (
            str(item.get("name", "")).lower(),
            str(item.get("address", "")).lower(),
        )
    )
    return {
        "hospitals": hospitals,
        "hospitalTypes": sorted(type_values, key=str.lower),
    }


@router.get("/hospitals/{uid}")
def get_hospital(
    uid: str,
    _user: CurrentUser = Depends(get_current_user),
):
    doc = store.get_doc(("hospitals", uid))
    if (
        not doc
        or doc.get("verificationStatus") != "approved"
        or _is_disabled(uid)
    ):
        raise HTTPException(status_code=404, detail="Hospital not found.")
    return _public_hospital(doc)


@router.get("/provider/hospital/profile")
def get_my_hospital_profile(
    user: CurrentUser = Depends(hospital_only),
):
    return _private_hospital(_approved_hospital_doc(user.uid))


@router.put("/provider/hospital/profile")
def update_my_hospital_profile(
    payload: HospitalProfileUpdate,
    user: CurrentUser = Depends(hospital_only),
):
    _approved_hospital_doc(user.uid)
    timestamp = now_iso()
    updated = store.update_doc(
        ("hospitals", user.uid),
        {
            "businessName": payload.name,
            "hospitalType": payload.hospitalType,
            "contactName": payload.contactName,
            "phone": payload.phone,
            "address": payload.address,
            "bio": payload.bio,
            "facilities": payload.facilities,
            "specialties": payload.specialties,
            "totalBeds": payload.totalBeds,
            "availableBeds": payload.availableBeds,
            "emergencyAvailable": payload.emergencyAvailable,
            "consultationFee": payload.consultationFee,
            "availableSlots": payload.availableSlots,
            "acceptingPatients": payload.acceptingPatients,
            "updatedAt": timestamp,
        },
    )
    return _private_hospital(updated)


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
        "service": str(index_doc.get("service") or "hospitals"),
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


@router.get("/provider/hospital/appointments")
def list_hospital_appointments(
    status: str = "",
    user: CurrentUser = Depends(hospital_only),
):
    _approved_hospital_doc(user.uid)
    if status and status not in {"upcoming", "completed", "cancelled"}:
        raise HTTPException(status_code=422, detail="Invalid appointment status.")
    docs = store.list_docs(("hospital_appointments", user.uid, "appointments"))
    if status:
        docs = [doc for doc in docs if doc.get("status") == status]
    docs.sort(key=lambda doc: str(doc.get("createdAt", "")), reverse=True)
    return [_appointment_response(doc) for doc in docs]


@router.patch("/provider/hospital/appointments/{appointment_id}/status")
def update_hospital_appointment_status(
    appointment_id: str,
    payload: HospitalAppointmentStatusUpdate,
    user: CurrentUser = Depends(hospital_only),
):
    _approved_hospital_doc(user.uid)
    index_path = (
        "hospital_appointments",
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
            else "Appointment cancelled by hospital"
        )
        message = (
            f"Your {index_doc.get('title', 'hospital')} appointment on "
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
