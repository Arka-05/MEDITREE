from __future__ import annotations

import uuid
from typing import Any

from fastapi import APIRouter, Depends, HTTPException

from ..auth import CurrentUser, get_current_user, require_roles
from ..roles import Role
from ..schemas import (
    PharmacyMedicineUpdate,
    PharmacyOrderStatusUpdate,
    PharmacyProfileUpdate,
)
from ..store import now_iso, store

router = APIRouter()
pharmacy_only = require_roles(Role.pharmacy)

ORDER_STATUSES = {
    "placed",
    "confirmed",
    "packed",
    "outForDelivery",
    "delivered",
    "cancelled",
}
TERMINAL_ORDER_STATUSES = {"delivered", "cancelled"}
STATUS_LABELS = {
    "placed": "placed",
    "confirmed": "confirmed",
    "packed": "packed",
    "outForDelivery": "out for delivery",
    "delivered": "delivered",
    "cancelled": "cancelled",
}


def _is_disabled(uid: str) -> bool:
    user_doc = store.get_doc(("users", uid))
    return bool(user_doc and user_doc.get("disabled"))


def _medicines(uid: str) -> list[dict[str, Any]]:
    return store.list_docs(("pharmacies", uid, "medicines"))


def _public_medicine(doc: dict[str, Any]) -> dict[str, Any]:
    stock = int(doc.get("stock") or 0)
    return {
        "id": str(doc.get("id") or ""),
        "name": str(doc.get("name") or ""),
        "description": str(doc.get("description") or ""),
        "category": str(doc.get("category") or "General"),
        "priceRupees": int(doc.get("priceRupees") or 0),
        "inStock": doc.get("inStock", True) is not False and stock > 0,
        "requiresPrescription": doc.get("requiresPrescription") is True,
        "unitLabel": str(doc.get("unitLabel") or "item"),
        "updatedAt": doc.get("updatedAt"),
    }


def _private_medicine(doc: dict[str, Any]) -> dict[str, Any]:
    return {
        **_public_medicine(doc),
        "stock": int(doc.get("stock") or 0),
        "inStockFlag": doc.get("inStock", True) is not False,
    }


def _public_pharmacy(doc: dict[str, Any]) -> dict[str, Any]:
    uid = str(doc.get("uid") or doc.get("id") or "")
    medicines = _medicines(uid)
    in_stock = sum(1 for item in medicines if _public_medicine(item)["inStock"])
    return {
        "uid": uid,
        "name": str(doc.get("businessName") or doc.get("name") or ""),
        "phone": str(doc.get("phone") or ""),
        "address": str(doc.get("address") or ""),
        "bio": str(doc.get("bio") or ""),
        "deliveryAvailable": doc.get("deliveryAvailable", True) is not False,
        "deliveryRadiusKm": int(doc.get("deliveryRadiusKm") or 0),
        "openingHours": str(doc.get("openingHours") or ""),
        "acceptingOrders": doc.get("acceptingOrders", True) is not False,
        "verified": doc.get("verificationStatus") == "approved",
        "medicineCount": len(medicines),
        "inStockMedicineCount": in_stock,
        "approvedAt": doc.get("approvedAt"),
        "updatedAt": doc.get("updatedAt"),
    }


def _private_pharmacy(doc: dict[str, Any]) -> dict[str, Any]:
    return {
        **_public_pharmacy(doc),
        "contactName": str(doc.get("contactName") or ""),
        "email": str(doc.get("email") or ""),
        "registrationNumber": str(doc.get("registrationNumber") or ""),
        "verificationStatus": str(doc.get("verificationStatus") or ""),
    }


def _approved_pharmacy_doc(uid: str) -> dict[str, Any]:
    doc = store.get_doc(("pharmacies", uid))
    if not doc or doc.get("verificationStatus") != "approved":
        raise HTTPException(
            status_code=403,
            detail="Only approved pharmacies can access the pharmacy workspace.",
        )
    if _is_disabled(uid):
        raise HTTPException(status_code=403, detail="Account is suspended.")
    return doc


def _matches_query(pharmacy: dict[str, Any], query: str) -> bool:
    if not query:
        return True
    needle = query.strip().lower()
    if not needle:
        return True
    haystack = " ".join(
        [
            str(pharmacy.get("name", "")),
            str(pharmacy.get("address", "")),
            str(pharmacy.get("bio", "")),
            str(pharmacy.get("openingHours", "")),
        ]
    ).lower()
    return needle in haystack


def _order_response(
    index_doc: dict[str, Any], *, include_patient: bool = True
) -> dict[str, Any]:
    patient_uid = str(index_doc.get("patientUid") or "")
    patient_profile: dict[str, Any] = {}
    if include_patient and patient_uid:
        patient_profile = (
            store.get_doc(("users", patient_uid, "profile", "me")) or {}
        )
    return {
        "id": str(index_doc.get("orderId") or index_doc.get("id") or ""),
        "orderId": str(index_doc.get("orderId") or index_doc.get("id") or ""),
        "patientUid": patient_uid,
        "patientName": str(
            index_doc.get("customerName")
            or patient_profile.get("name")
            or ""
        ),
        "patientPhone": str(
            index_doc.get("phone") or patient_profile.get("phone") or ""
        ),
        "address": str(
            index_doc.get("address") or patient_profile.get("address") or ""
        ),
        "providerId": str(index_doc.get("providerId") or ""),
        "providerName": str(index_doc.get("providerName") or ""),
        "medicineId": str(index_doc.get("medicineId") or ""),
        "medicineName": str(index_doc.get("medicineName") or ""),
        "price": str(index_doc.get("price") or ""),
        "quantity": int(index_doc.get("quantity") or 0),
        "requiresPrescription": index_doc.get("requiresPrescription") is True,
        "prescriptionName": index_doc.get("prescriptionName"),
        "notes": str(index_doc.get("notes") or ""),
        "status": str(index_doc.get("status") or "placed"),
        "createdAt": index_doc.get("createdAt"),
        "updatedAt": index_doc.get("updatedAt"),
    }


def _restock_medicine(provider_id: str, medicine_id: str, quantity: int) -> None:
    if not medicine_id or quantity <= 0:
        return
    path = ("pharmacies", provider_id, "medicines", medicine_id)
    med = store.get_doc(path)
    if not med:
        return
    new_stock = int(med.get("stock") or 0) + quantity
    store.update_doc(
        path,
        {"stock": new_stock, "updatedAt": now_iso()},
    )


@router.get("/pharmacies")
def list_pharmacies(
    q: str = "",
    _user: CurrentUser = Depends(get_current_user),
):
    pharmacies: list[dict[str, Any]] = []
    for doc in store.list_docs(("pharmacies",)):
        if doc.get("verificationStatus") != "approved":
            continue
        uid = str(doc.get("uid") or doc.get("id") or "")
        if not uid or _is_disabled(uid):
            continue
        public = _public_pharmacy(doc)
        if not _matches_query(public, q):
            continue
        pharmacies.append(public)

    pharmacies.sort(
        key=lambda item: (
            str(item.get("name", "")).lower(),
            str(item.get("address", "")).lower(),
        )
    )
    return {"pharmacies": pharmacies}


@router.get("/pharmacies/{uid}")
def get_pharmacy(
    uid: str,
    _user: CurrentUser = Depends(get_current_user),
):
    doc = store.get_doc(("pharmacies", uid))
    if (
        not doc
        or doc.get("verificationStatus") != "approved"
        or _is_disabled(uid)
    ):
        raise HTTPException(status_code=404, detail="Pharmacy not found.")
    medicines = [
        _public_medicine(item) for item in _medicines(uid)
    ]
    medicines.sort(key=lambda item: str(item.get("name", "")).lower())
    return {**_public_pharmacy(doc), "medicines": medicines}


@router.get("/provider/pharmacy/profile")
def get_my_pharmacy_profile(
    user: CurrentUser = Depends(pharmacy_only),
):
    return _private_pharmacy(_approved_pharmacy_doc(user.uid))


@router.put("/provider/pharmacy/profile")
def update_my_pharmacy_profile(
    payload: PharmacyProfileUpdate,
    user: CurrentUser = Depends(pharmacy_only),
):
    _approved_pharmacy_doc(user.uid)
    updated = store.update_doc(
        ("pharmacies", user.uid),
        {
            "businessName": payload.name,
            "phone": payload.phone,
            "address": payload.address,
            "bio": payload.bio,
            "deliveryAvailable": payload.deliveryAvailable,
            "deliveryRadiusKm": payload.deliveryRadiusKm,
            "openingHours": payload.openingHours,
            "acceptingOrders": payload.acceptingOrders,
            "updatedAt": now_iso(),
        },
    )
    return _private_pharmacy(updated)


@router.get("/provider/pharmacy/medicines")
def list_my_medicines(
    user: CurrentUser = Depends(pharmacy_only),
):
    _approved_pharmacy_doc(user.uid)
    items = [_private_medicine(item) for item in _medicines(user.uid)]
    items.sort(key=lambda item: str(item.get("name", "")).lower())
    return items


@router.post("/provider/pharmacy/medicines", status_code=201)
def create_my_medicine(
    payload: PharmacyMedicineUpdate,
    user: CurrentUser = Depends(pharmacy_only),
):
    _approved_pharmacy_doc(user.uid)
    timestamp = now_iso()
    medicine_id = uuid.uuid4().hex
    created = store.set_doc(
        ("pharmacies", user.uid, "medicines", medicine_id),
        {
            "uid": user.uid,
            **payload.model_dump(),
            "createdAt": timestamp,
            "updatedAt": timestamp,
        },
    )
    return _private_medicine(created)


@router.put("/provider/pharmacy/medicines/{medicine_id}")
def update_my_medicine(
    medicine_id: str,
    payload: PharmacyMedicineUpdate,
    user: CurrentUser = Depends(pharmacy_only),
):
    _approved_pharmacy_doc(user.uid)
    path = ("pharmacies", user.uid, "medicines", medicine_id)
    if not store.get_doc(path):
        raise HTTPException(status_code=404, detail="Medicine not found.")
    updated = store.update_doc(
        path,
        {**payload.model_dump(), "updatedAt": now_iso()},
    )
    return _private_medicine(updated)


@router.delete("/provider/pharmacy/medicines/{medicine_id}")
def delete_my_medicine(
    medicine_id: str,
    user: CurrentUser = Depends(pharmacy_only),
):
    _approved_pharmacy_doc(user.uid)
    path = ("pharmacies", user.uid, "medicines", medicine_id)
    if not store.get_doc(path):
        raise HTTPException(status_code=404, detail="Medicine not found.")
    store.delete_doc(path)
    return {"deleted": True}


@router.get("/provider/pharmacy/orders")
def list_pharmacy_orders(
    status: str = "",
    user: CurrentUser = Depends(pharmacy_only),
):
    _approved_pharmacy_doc(user.uid)
    if status and status not in ORDER_STATUSES:
        raise HTTPException(status_code=422, detail="Invalid order status.")
    docs = store.list_docs(("pharmacy_orders", user.uid, "orders"))
    if status:
        docs = [doc for doc in docs if doc.get("status") == status]
    docs.sort(
        key=lambda doc: str(doc.get("createdAt", "")), reverse=True
    )
    return [_order_response(doc) for doc in docs]


@router.patch("/provider/pharmacy/orders/{order_id}/status")
def update_pharmacy_order_status(
    order_id: str,
    payload: PharmacyOrderStatusUpdate,
    user: CurrentUser = Depends(pharmacy_only),
):
    _approved_pharmacy_doc(user.uid)
    index_path = ("pharmacy_orders", user.uid, "orders", order_id)
    index_doc = store.get_doc(index_path)
    if not index_doc:
        raise HTTPException(status_code=404, detail="Order not found.")
    current_status = str(index_doc.get("status") or "placed")
    if current_status in TERMINAL_ORDER_STATUSES:
        raise HTTPException(
            status_code=409,
            detail="This order can no longer be updated.",
        )
    timestamp = now_iso()
    updated_index = store.update_doc(
        index_path,
        {"status": payload.status, "updatedAt": timestamp},
    )
    patient_uid = str(index_doc.get("patientUid") or "")
    if patient_uid:
        patient_path = ("users", patient_uid, "medicine-orders", order_id)
        if store.get_doc(patient_path):
            store.update_doc(
                patient_path,
                {"status": payload.status, "updatedAt": timestamp},
            )
        store.save(
            patient_uid,
            "notifications",
            {
                "title": "Medicine order updated",
                "message": (
                    f"Your order for {index_doc.get('medicineName', 'medicine')} "
                    f"is now {STATUS_LABELS.get(payload.status, payload.status)}."
                ),
                "read": False,
                "createdAt": timestamp,
            },
        )
    if payload.status == "cancelled":
        _restock_medicine(
            user.uid,
            str(index_doc.get("medicineId") or ""),
            int(index_doc.get("quantity") or 0),
        )
    return _order_response(updated_index)
