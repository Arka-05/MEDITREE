from __future__ import annotations

import re
from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator, model_validator

EMAIL_RE = re.compile(r"^[\w.+-]+@[\w-]+(\.[\w-]+)+$")
PHONE_RE = re.compile(r"^\+?[\d\s-]{7,20}$")


def _clean_text(value: str) -> str:
    return " ".join(value.strip().split())


def validate_email(value: str) -> str:
    email = value.strip().lower()
    if not email or len(email) > 254 or not EMAIL_RE.match(email):
        raise ValueError("Enter a valid email address.")
    return email


def validate_phone(value: str) -> str:
    phone = _clean_text(value)
    if not PHONE_RE.match(phone) or len(re.sub(r"\D", "", phone)) < 7:
        raise ValueError("Enter a valid phone number.")
    return phone


class Profile(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    email: str = Field(default="", max_length=254)
    phone: str = Field(default="", max_length=32)
    address: str = Field(default="", max_length=500)
    bloodGroup: str = Field(default="", max_length=16)
    height: str = Field(default="", max_length=32)
    weight: str = Field(default="", max_length=32)
    allergies: str = Field(default="", max_length=1000)

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        cleaned = _clean_text(value)
        if not cleaned:
            raise ValueError("Name is required.")
        return cleaned

    @field_validator("email")
    @classmethod
    def clean_email(cls, value: str) -> str:
        if not value.strip():
            return ""
        return validate_email(value)


class Appointment(BaseModel):
    service: Literal[
        "ambulance", "doctors", "hospitals", "pharmacy", "nurses", "tests"
    ]
    title: str = Field(min_length=1, max_length=160)
    subtitle: str = Field(default="", max_length=240)
    date: str = Field(min_length=1, max_length=40)
    time: str = Field(min_length=1, max_length=40)
    location: str = Field(min_length=1, max_length=500)
    price: str = Field(min_length=1, max_length=40)
    providerId: Optional[str] = Field(default=None, max_length=128)

    @field_validator("title", "subtitle", "date", "time", "location", "price")
    @classmethod
    def strip_text(cls, value: str) -> str:
        return value.strip()

    @field_validator("providerId")
    @classmethod
    def clean_provider_id(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        cleaned = value.strip()
        return cleaned or None


SLOT_RE = re.compile(r"^(0[1-9]|1[0-2]):[0-5][0-9] (AM|PM)$")


def _clean_slot_list(values: list[str], *, max_items: int = 16) -> list[str]:
    cleaned: list[str] = []
    seen: set[str] = set()
    for raw in values:
        slot = " ".join(raw.strip().split())
        if not SLOT_RE.match(slot):
            raise ValueError("Slots must use HH:MM AM/PM format.")
        if slot not in seen:
            seen.add(slot)
            cleaned.append(slot)
    if len(cleaned) > max_items:
        raise ValueError(f"List at most {max_items} appointment slots.")
    return cleaned


def _clean_unique_list(
    values: list[str], *, max_items: int, max_length: int, label: str
) -> list[str]:
    cleaned: list[str] = []
    seen: set[str] = set()
    for raw in values:
        item = _clean_text(raw)
        if not item:
            continue
        if len(item) > max_length:
            raise ValueError(f"Each {label} must be {max_length} characters or fewer.")
        key = item.lower()
        if key not in seen:
            seen.add(key)
            cleaned.append(item)
    if len(cleaned) > max_items:
        raise ValueError(f"List at most {max_items} {label}s.")
    return cleaned


class DoctorProfileUpdate(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    clinicName: str = Field(min_length=2, max_length=160)
    specialization: str = Field(min_length=2, max_length=100)
    qualification: str = Field(min_length=2, max_length=200)
    experienceYears: int = Field(ge=0, le=60)
    consultationFee: int = Field(ge=0, le=1000000)
    bio: str = Field(default="", max_length=2000)
    languages: list[str] = Field(default_factory=list, max_length=10)
    clinicAddress: str = Field(min_length=5, max_length=500)
    availableSlots: list[str] = Field(default_factory=list, max_length=16)
    acceptingPatients: bool = True

    @field_validator(
        "name",
        "clinicName",
        "specialization",
        "qualification",
        "clinicAddress",
    )
    @classmethod
    def clean_text(cls, value: str) -> str:
        cleaned = _clean_text(value)
        if not cleaned:
            raise ValueError("This field is required.")
        return cleaned

    @field_validator("bio")
    @classmethod
    def clean_bio(cls, value: str) -> str:
        return _clean_text(value)

    @field_validator("languages")
    @classmethod
    def clean_languages(cls, values: list[str]) -> list[str]:
        cleaned: list[str] = []
        seen: set[str] = set()
        for raw in values:
            item = _clean_text(raw)
            if not item:
                continue
            if len(item) > 30:
                raise ValueError("Each language must be 30 characters or fewer.")
            key = item.lower()
            if key not in seen:
                seen.add(key)
                cleaned.append(item)
        if len(cleaned) > 10:
            raise ValueError("List at most 10 languages.")
        return cleaned

    @field_validator("availableSlots")
    @classmethod
    def clean_slots(cls, values: list[str]) -> list[str]:
        return _clean_slot_list(values, max_items=16)


class DoctorAppointmentStatusUpdate(BaseModel):
    status: Literal["completed", "cancelled"]


class HospitalProfileUpdate(BaseModel):
    name: str = Field(min_length=2, max_length=160)
    hospitalType: Literal["Private", "Government", "Trust", "Clinic"]
    contactName: str = Field(min_length=2, max_length=120)
    phone: str = Field(min_length=7, max_length=32)
    address: str = Field(min_length=5, max_length=500)
    bio: str = Field(default="", max_length=2000)
    facilities: list[str] = Field(default_factory=list, max_length=30)
    specialties: list[str] = Field(default_factory=list, max_length=30)
    totalBeds: int = Field(ge=0, le=10000)
    availableBeds: int = Field(ge=0, le=10000)
    emergencyAvailable: bool = False
    consultationFee: int = Field(ge=0, le=1000000)
    availableSlots: list[str] = Field(default_factory=list, max_length=16)
    acceptingPatients: bool = True

    @field_validator("name", "contactName", "address")
    @classmethod
    def clean_required_text(cls, value: str) -> str:
        cleaned = _clean_text(value)
        if not cleaned:
            raise ValueError("This field is required.")
        return cleaned

    @field_validator("phone")
    @classmethod
    def clean_phone(cls, value: str) -> str:
        return validate_phone(value)

    @field_validator("bio")
    @classmethod
    def clean_bio(cls, value: str) -> str:
        return _clean_text(value)

    @field_validator("facilities")
    @classmethod
    def clean_facilities(cls, values: list[str]) -> list[str]:
        return _clean_unique_list(
            values, max_items=30, max_length=50, label="facility"
        )

    @field_validator("specialties")
    @classmethod
    def clean_specialties(cls, values: list[str]) -> list[str]:
        return _clean_unique_list(
            values, max_items=30, max_length=60, label="speciality"
        )

    @field_validator("availableSlots")
    @classmethod
    def clean_slots(cls, values: list[str]) -> list[str]:
        return _clean_slot_list(values, max_items=16)

    @model_validator(mode="after")
    def validate_bed_counts(self) -> "HospitalProfileUpdate":
        if self.availableBeds > self.totalBeds:
            raise ValueError("Available beds cannot exceed total beds.")
        return self


class HospitalAppointmentStatusUpdate(BaseModel):
    status: Literal["completed", "cancelled"]


class PharmacyProfileUpdate(BaseModel):
    name: str = Field(min_length=2, max_length=160)
    phone: str = Field(min_length=7, max_length=32)
    address: str = Field(min_length=5, max_length=500)
    bio: str = Field(default="", max_length=2000)
    deliveryAvailable: bool = True
    deliveryRadiusKm: int = Field(default=5, ge=0, le=100)
    openingHours: str = Field(default="", max_length=120)
    acceptingOrders: bool = True

    @field_validator("name", "address")
    @classmethod
    def clean_required_text(cls, value: str) -> str:
        cleaned = _clean_text(value)
        if not cleaned:
            raise ValueError("This field is required.")
        return cleaned

    @field_validator("phone")
    @classmethod
    def clean_phone(cls, value: str) -> str:
        return validate_phone(value)

    @field_validator("bio", "openingHours")
    @classmethod
    def clean_optional_text(cls, value: str) -> str:
        return _clean_text(value)


class PharmacyMedicineUpdate(BaseModel):
    name: str = Field(min_length=2, max_length=160)
    description: str = Field(default="", max_length=1000)
    category: str = Field(min_length=1, max_length=60)
    priceRupees: int = Field(ge=1, le=1000000)
    stock: int = Field(ge=0, le=1000000)
    inStock: bool = True
    requiresPrescription: bool = False
    unitLabel: str = Field(default="strip", min_length=1, max_length=40)

    @field_validator("name", "description", "category", "unitLabel")
    @classmethod
    def clean_medicine_text(cls, value: str) -> str:
        return _clean_text(value)


class PharmacyOrderStatusUpdate(BaseModel):
    status: Literal[
        "confirmed", "packed", "outForDelivery", "delivered", "cancelled"
    ]


class NurseProfileUpdate(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    agencyName: str = Field(default="", max_length=160)
    qualification: str = Field(min_length=2, max_length=200)
    services: list[str] = Field(default_factory=list, max_length=20)
    experienceYears: int = Field(ge=0, le=60)
    dailyRate: int = Field(ge=0, le=1000000)
    bio: str = Field(default="", max_length=2000)
    languages: list[str] = Field(default_factory=list, max_length=10)
    serviceArea: str = Field(min_length=5, max_length=500)
    availableSlots: list[str] = Field(default_factory=list, max_length=16)
    acceptingPatients: bool = True

    @field_validator("name", "qualification", "serviceArea")
    @classmethod
    def clean_required_text(cls, value: str) -> str:
        cleaned = _clean_text(value)
        if not cleaned:
            raise ValueError("This field is required.")
        return cleaned

    @field_validator("agencyName", "bio")
    @classmethod
    def clean_optional_text(cls, value: str) -> str:
        return _clean_text(value)

    @field_validator("services")
    @classmethod
    def clean_services(cls, values: list[str]) -> list[str]:
        cleaned = _clean_unique_list(
            values, max_items=20, max_length=60, label="service"
        )
        if not cleaned:
            raise ValueError("Select at least one nursing service.")
        return cleaned

    @field_validator("languages")
    @classmethod
    def clean_languages(cls, values: list[str]) -> list[str]:
        return _clean_unique_list(
            values, max_items=10, max_length=30, label="language"
        )

    @field_validator("availableSlots")
    @classmethod
    def clean_slots(cls, values: list[str]) -> list[str]:
        return _clean_slot_list(values, max_items=16)


class NurseAppointmentStatusUpdate(BaseModel):
    status: Literal["completed", "cancelled"]


class Ambulance(BaseModel):
    pickupAddress: str = Field(min_length=3, max_length=500)
    destinationAddress: str = Field(min_length=3, max_length=500)
    patientName: str = Field(min_length=1, max_length=120)
    phone: str = Field(min_length=7, max_length=32)
    notes: str = Field(default="", max_length=1000)
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)

    @field_validator("phone")
    @classmethod
    def clean_phone(cls, value: str) -> str:
        return validate_phone(value)


class Order(BaseModel):
    medicineName: str = Field(min_length=1, max_length=160)
    price: str = Field(min_length=1, max_length=40)
    quantity: int = Field(gt=0, le=100)
    customerName: str = Field(min_length=1, max_length=120)
    phone: str = Field(min_length=7, max_length=32)
    address: str = Field(min_length=3, max_length=500)
    prescriptionName: Optional[str] = Field(default=None, max_length=240)
    prescriptionPath: Optional[str] = Field(default=None, max_length=500)
    requiresPrescription: bool = False
    notes: str = Field(default="", max_length=1000)
    providerId: Optional[str] = Field(default=None, max_length=128)
    medicineId: Optional[str] = Field(default=None, max_length=128)

    @field_validator("phone")
    @classmethod
    def clean_phone(cls, value: str) -> str:
        return validate_phone(value)

    @field_validator("providerId", "medicineId")
    @classmethod
    def clean_optional_id(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        cleaned = value.strip()
        return cleaned or None


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=4000)


class RejectRequest(BaseModel):
    reason: str = Field(min_length=5, max_length=500)

    @field_validator("reason")
    @classmethod
    def clean_reason(cls, value: str) -> str:
        cleaned = _clean_text(value)
        if len(cleaned) < 5:
            raise ValueError("Please provide a clear rejection reason.")
        return cleaned


class SuspendRequest(BaseModel):
    reason: str = Field(min_length=5, max_length=500)

    @field_validator("reason")
    @classmethod
    def clean_reason(cls, value: str) -> str:
        cleaned = _clean_text(value)
        if len(cleaned) < 5:
            raise ValueError("Please provide a clear suspension reason.")
        return cleaned
