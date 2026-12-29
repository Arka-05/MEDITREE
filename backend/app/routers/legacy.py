import json
import logging
import uuid

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from google import genai
from google.genai import types

from ..auth import CurrentUser, get_current_user, get_uid
from ..config import settings
from ..schemas import Ambulance, Appointment, ChatRequest, Order, Profile
from ..storage_service import StorageError, storage_service
from ..store import now_iso, store
from ..uploads import (
    ALLOWED_IMAGE_TYPES,
    UploadValidationError,
    read_validated_upload,
)

logger = logging.getLogger(__name__)
router = APIRouter()


def _save(uid: str, col: str, data: dict, doc_id: str | None = None) -> dict:
    return store.save(uid, col, data, doc_id)


def _one(uid: str, col: str, doc_id: str) -> dict:
    try:
        return store.one(uid, col, doc_id)
    except KeyError:
        raise HTTPException(status_code=404, detail="Not found")


@router.get("/profile")
def get_profile(uid: str = Depends(get_uid)):
    return _one(uid, "profile", "me")


@router.put("/profile")
def put_profile(p: Profile, uid: str = Depends(get_uid)):
    return _save(uid, "profile", p.model_dump(), "me")


APPOINTMENT_PROVIDER_CONFIG: dict[str, tuple[str, str, str]] = {
    "doctors": ("doctors", "doctor_appointments", "doctor"),
    "hospitals": ("hospitals", "hospital_appointments", "hospital"),
    "nurses": ("nurses", "nurse_appointments", "nurse"),
}


def _provider_index_path(
    service: str, provider_id: str, appointment_id: str
) -> tuple[str, str, str, str] | None:
    config = APPOINTMENT_PROVIDER_CONFIG.get(str(service))
    if not config:
        return None
    _, index_collection, _ = config
    return (index_collection, provider_id, "appointments", appointment_id)


def _validate_appointment_provider(
    service: str, provider_id: str, *, date: str, time: str
) -> dict:
    config = APPOINTMENT_PROVIDER_CONFIG.get(service)
    if not config:
        raise HTTPException(
            status_code=422,
            detail="providerId is only supported for doctor, hospital and nurse appointments.",
        )
    collection, index_collection, label = config
    provider = store.get_doc((collection, provider_id))
    if not provider or provider.get("verificationStatus") != "approved":
        raise HTTPException(
            status_code=404, detail=f"Verified {label} not found."
        )
    provider_user = store.get_doc(("users", provider_id))
    if provider_user and provider_user.get("disabled"):
        raise HTTPException(
            status_code=404, detail=f"Verified {label} not found."
        )
    if provider.get("acceptingPatients") is False:
        raise HTTPException(
            status_code=409,
            detail=f"This {label} is not accepting new appointments.",
        )
    slots = provider.get("availableSlots")
    published = [str(slot) for slot in slots] if isinstance(slots, list) else []
    if time not in published:
        raise HTTPException(
            status_code=422,
            detail=f"Selected time is not in the {label}'s published availability.",
        )
    for existing in store.list_docs((index_collection, provider_id, "appointments")):
        if (
            existing.get("status") == "upcoming"
            and str(existing.get("date", "")) == date
            and str(existing.get("time", "")) == time
        ):
            raise HTTPException(
                status_code=409,
                detail="This appointment slot is already booked.",
            )
    return provider


def _validate_pharmacy_order(item, uid: str) -> dict:
    provider_id = str(getattr(item, "providerId", "") or "")
    pharmacy = store.get_doc(("pharmacies", provider_id))
    if not pharmacy or pharmacy.get("verificationStatus") != "approved":
        raise HTTPException(
            status_code=404, detail="Verified pharmacy not found."
        )
    pharmacy_user = store.get_doc(("users", provider_id))
    if pharmacy_user and pharmacy_user.get("disabled"):
        raise HTTPException(
            status_code=404, detail="Verified pharmacy not found."
        )
    if pharmacy.get("acceptingOrders") is False:
        raise HTTPException(
            status_code=409,
            detail="This pharmacy is not accepting new orders.",
        )
    medicine_id = str(getattr(item, "medicineId", "") or "")
    if not medicine_id:
        raise HTTPException(
            status_code=422,
            detail="Choose a medicine from the pharmacy's inventory.",
        )
    medicine = store.get_doc(
        ("pharmacies", provider_id, "medicines", medicine_id)
    )
    if not medicine:
        raise HTTPException(
            status_code=404, detail="Medicine not found in this pharmacy."
        )
    stock = int(medicine.get("stock") or 0)
    if medicine.get("inStock", True) is False or stock < int(item.quantity):
        raise HTTPException(
            status_code=409,
            detail="This medicine is not available in the requested quantity.",
        )
    requires_prescription = medicine.get("requiresPrescription") is True
    prescription_path = str(getattr(item, "prescriptionPath", "") or "")
    prescription_name = str(getattr(item, "prescriptionName", "") or "").strip()
    if requires_prescription:
        if (
            not prescription_name
            or not prescription_path.startswith(f"users/{uid}/prescriptions/")
        ):
            raise HTTPException(
                status_code=422,
                detail="Upload and verify a prescription before ordering this medicine.",
            )
    return {
        "pharmacy": pharmacy,
        "medicine": medicine,
        "requiresPrescription": requires_prescription,
    }


def _restock_pharmacy_medicine(
    provider_id: str, medicine_id: str, quantity: int
) -> None:
    if not provider_id or not medicine_id or quantity <= 0:
        return
    path = ("pharmacies", provider_id, "medicines", medicine_id)
    medicine = store.get_doc(path)
    if not medicine:
        return
    store.update_doc(
        path,
        {
            "stock": int(medicine.get("stock") or 0) + quantity,
            "updatedAt": now_iso(),
        },
    )


def _register_resource(path: str, model, first_status: str) -> None:
    def create(item: model, uid: str = Depends(get_uid)):
        provider_id = getattr(item, "providerId", None)
        provider_index_path = None
        pharmacy_validation = None
        timestamp = now_iso()
        if path == "appointments" and provider_id:
            _validate_appointment_provider(
                item.service, provider_id, date=item.date, time=item.time
            )
            provider_index_path = _provider_index_path(
                item.service, provider_id, ""
            )
        elif path == "medicine-orders":
            if not provider_id:
                raise HTTPException(
                    status_code=422,
                    detail="Choose a verified pharmacy and medicine.",
                )
            pharmacy_validation = _validate_pharmacy_order(item, uid)
        payload = {
            **item.model_dump(),
            "status": first_status,
            "createdAt": timestamp,
        }
        if pharmacy_validation:
            pharmacy = pharmacy_validation["pharmacy"]
            medicine = pharmacy_validation["medicine"]
            payload.update(
                {
                    "medicineName": str(medicine.get("name") or ""),
                    "price": f"Rs. {int(medicine.get('priceRupees') or 0)}",
                    "requiresPrescription": pharmacy_validation[
                        "requiresPrescription"
                    ],
                    "providerName": str(
                        pharmacy.get("businessName") or pharmacy.get("name") or ""
                    ),
                    "medicineId": str(medicine.get("id") or ""),
                }
            )
        doc = _save(uid, path, payload)
        if pharmacy_validation:
            provider_id = str(provider_id)
            medicine = pharmacy_validation["medicine"]
            medicine_id = str(medicine.get("id") or "")
            new_stock = int(medicine.get("stock") or 0) - int(doc["quantity"])
            store.update_doc(
                ("pharmacies", provider_id, "medicines", medicine_id),
                {"stock": max(0, new_stock), "updatedAt": timestamp},
            )
            store.set_doc(
                ("pharmacy_orders", provider_id, "orders", doc["id"]),
                {
                    "orderId": doc["id"],
                    "patientUid": uid,
                    "providerId": provider_id,
                    "providerName": doc.get("providerName", ""),
                    "medicineId": medicine_id,
                    "medicineName": doc["medicineName"],
                    "price": doc["price"],
                    "quantity": doc["quantity"],
                    "customerName": doc.get("customerName", ""),
                    "phone": doc.get("phone", ""),
                    "address": doc.get("address", ""),
                    "requiresPrescription": doc.get("requiresPrescription", False),
                    "prescriptionName": doc.get("prescriptionName"),
                    "notes": doc.get("notes", ""),
                    "status": doc["status"],
                    "createdAt": timestamp,
                    "updatedAt": timestamp,
                },
            )
            _save(
                provider_id,
                "notifications",
                {
                    "title": "New medicine order",
                    "read": False,
                    "message": (
                        f"New order for {doc['medicineName']} "
                        f"(x{doc['quantity']}) from {doc.get('customerName') or 'a patient'}."
                    ),
                    "createdAt": timestamp,
                },
            )
        if path == "appointments" and provider_id and provider_index_path:
            index_collection = provider_index_path[0]
            store.set_doc(
                (index_collection, provider_id, "appointments", doc["id"]),
                {
                    "appointmentId": doc["id"],
                    "patientUid": uid,
                    "providerId": provider_id,
                    "service": doc["service"],
                    "title": doc["title"],
                    "subtitle": doc.get("subtitle", ""),
                    "date": doc["date"],
                    "time": doc["time"],
                    "location": doc["location"],
                    "price": doc["price"],
                    "status": doc["status"],
                    "createdAt": timestamp,
                    "updatedAt": timestamp,
                },
            )
            _save(
                provider_id,
                "notifications",
                {
                    "title": "New appointment request",
                    "read": False,
                    "message": (
                        f"New {doc['title']} appointment on {doc['date']} "
                        f"at {doc['time']}."
                    ),
                    "createdAt": timestamp,
                },
            )
        is_medicine_order = path == "medicine-orders"
        _save(
            uid,
            "notifications",
            {
                "title": "Order placed" if is_medicine_order else "Request received",
                "read": False,
                "message": (
                    f"Your order for {doc.get('medicineName', 'medicine')} was placed."
                    if is_medicine_order
                    else f"Your {path} request was received."
                ),
                "createdAt": timestamp,
            },
        )
        return doc

    def listing(uid: str = Depends(get_uid)):
        docs = store.all_docs(uid, path)
        return sorted(
            docs, key=lambda doc: str(doc.get("createdAt", "")), reverse=True
        )

    def cancel(doc_id: str, uid: str = Depends(get_uid)):
        doc = _one(uid, path, doc_id)
        if path == "medicine-orders":
            current_status = str(doc.get("status") or "")
            if current_status == "delivered":
                raise HTTPException(
                    status_code=409,
                    detail="Delivered orders can no longer be cancelled.",
                )
            if current_status == "cancelled":
                return doc
        saved = _save(uid, path, {**doc, "status": "cancelled"}, doc_id)
        provider_id = saved.get("providerId")
        if path == "appointments" and provider_id:
            index_path = _provider_index_path(
                str(saved.get("service", "")), str(provider_id), doc_id
            )
            if index_path and store.get_doc(index_path):
                timestamp = now_iso()
                store.update_doc(
                    index_path,
                    {"status": "cancelled", "updatedAt": timestamp},
                )
                _save(
                    str(provider_id),
                    "notifications",
                    {
                        "title": "Appointment cancelled",
                        "read": False,
                        "message": (
                            f"Patient cancelled the {saved.get('title', 'appointment')} "
                            f"appointment on {saved.get('date', '')}."
                        ),
                        "createdAt": timestamp,
                    },
                )
        if path == "medicine-orders" and provider_id:
            provider_id = str(provider_id)
            index_path = ("pharmacy_orders", provider_id, "orders", doc_id)
            if store.get_doc(index_path):
                timestamp = now_iso()
                already_cancelled = doc.get("status") == "cancelled"
                store.update_doc(
                    index_path,
                    {"status": "cancelled", "updatedAt": timestamp},
                )
                if not already_cancelled:
                    _restock_pharmacy_medicine(
                        provider_id,
                        str(saved.get("medicineId") or ""),
                        int(saved.get("quantity") or 0),
                    )
                _save(
                    provider_id,
                    "notifications",
                    {
                        "title": "Order cancelled",
                        "read": False,
                        "message": (
                            f"Patient cancelled the order for "
                            f"{saved.get('medicineName', 'medicine')}."
                        ),
                        "createdAt": timestamp,
                    },
                )
        return saved

    router.add_api_route(
        f"/{path}",
        create,
        methods=["POST"],
        status_code=201,
    )
    router.add_api_route(f"/{path}", listing, methods=["GET"])
    router.add_api_route(f"/{path}/{{doc_id}}/cancel", cancel, methods=["PATCH"])


_register_resource("appointments", Appointment, "upcoming")
_register_resource("ambulance-requests", Ambulance, "requested")
_register_resource("medicine-orders", Order, "placed")


@router.get("/reports")
def reports(uid: str = Depends(get_uid)):
    return store.all_docs(uid, "reports")


@router.get("/notifications")
def notifications(uid: str = Depends(get_uid)):
    docs = store.all_docs(uid, "notifications")
    return sorted(
        docs, key=lambda doc: str(doc.get("createdAt", "")), reverse=True
    )


@router.patch("/notifications/{doc_id}/read")
def mark_read(doc_id: str, uid: str = Depends(get_uid)):
    doc = _one(uid, "notifications", doc_id)
    return _save(uid, "notifications", {**doc, "read": True}, doc_id)


@router.post("/chat")
def emergency_chat(req: ChatRequest, uid: str = Depends(get_uid)):
    if not settings.gemini_api_key:
        raise HTTPException(status_code=500, detail="AI service is not configured.")
    client = genai.Client(api_key=settings.gemini_api_key)
    try:
        response = client.models.generate_content(
            model=settings.gemini_model,
            contents=req.message,
            config=types.GenerateContentConfig(
                system_instruction=(
                    "You are MEDI-TREE's 24x7 emergency first-aid assistant. "
                    "Give calm, concise, step-by-step first-aid guidance in plain language. "
                    "If symptoms sound life-threatening (chest pain, heavy bleeding, "
                    "trouble breathing, stroke signs, unconsciousness), immediately tell "
                    "the user to call 108/112 or book an ambulance. Never prescribe "
                    "medication or claim to diagnose conditions."
                ),
            ),
        )
        return {"reply": response.text}
    except Exception:
        logger.exception("Gemini emergency chat failed for uid=%s", uid)
        raise HTTPException(
            status_code=500, detail="Unable to get an AI response right now."
        )


@router.post("/analyze-prescription")
async def analyze_prescription(
    file: UploadFile = File(...),
    medicine_name: str = Form(""),
    user: CurrentUser = Depends(get_current_user),
):
    try:
        validated = await read_validated_upload(
            file, ALLOWED_IMAGE_TYPES, settings.max_upload_bytes
        )
    except UploadValidationError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.message)
    medicine_name = medicine_name.strip()[:160]
    if not settings.gemini_api_key:
        raise HTTPException(status_code=500, detail="AI service is not configured.")

    prompt = f"""
    You are a pharmacy prescription verification assistant.
    Analyze this uploaded image carefully.
    The user is trying to order: "{medicine_name or 'Not specified'}".

    Respond ONLY in valid JSON with these exact keys:
    {{
      "is_valid_prescription": true or false,
      "medicine_matched": true or false,
      "medicines_found": ["list of medicine names readable on the prescription"],
      "doctor_or_clinic": "name if visible, else Unknown",
      "summary": "1-2 short sentences explaining what was found or why it is invalid"
    }}
    """
    client = genai.Client(api_key=settings.gemini_api_key)
    try:
        response = client.models.generate_content(
            model=settings.gemini_model,
            contents=[
                types.Part.from_bytes(
                    data=validated.data, mime_type=validated.content_type
                ),
                prompt,
            ],
            config=types.GenerateContentConfig(response_mime_type="application/json"),
        )
        result = json.loads(response.text)
        if not isinstance(result, dict):
            raise ValueError("Unexpected AI response")
    except Exception:
        logger.exception(
            "Prescription analysis failed for uid=%s", user.uid
        )
        raise HTTPException(
            status_code=500,
            detail="Failed to analyze prescription. Please try again.",
        )

    object_path = (
        f"users/{user.uid}/prescriptions/{uuid.uuid4().hex}{validated.extension}"
    )
    try:
        storage_service.upload_bytes(
            object_path, validated.data, validated.content_type
        )
    except StorageError:
        logger.exception("Prescription upload failed for uid=%s", user.uid)
        raise HTTPException(
            status_code=500, detail="Unable to securely store the prescription."
        )
    result["storage_path"] = object_path
    result["prescription_name"] = validated.original_name
    return result
