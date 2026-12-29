import os
import sys
import unittest
from pathlib import Path

os.environ["DEMO_MODE"] = "1"
os.environ.pop("GEMINI_API_KEY", None)

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from fastapi.testclient import TestClient  # noqa: E402

import main  # noqa: E402
from app.storage_service import storage_service  # noqa: E402
from app.store import store  # noqa: E402

JPEG_BYTES = b"\xff\xd8\xff\xe0" + b"0" * 32
PNG_BYTES = b"\x89PNG\r\n\x1a\n" + b"0" * 32
PDF_BYTES = b"%PDF-1.4\n" + b"0" * 32


def headers(uid: str, role: str = "patient") -> dict[str, str]:
    return {"X-Demo-User": uid, "X-Demo-Role": role}


def provider_form(provider_type: str = "doctor") -> dict[str, str]:
    return {
        "provider_type": provider_type,
        "contact_name": "Dr Test Person",
        "business_name": "Test Clinic",
        "email": "provider@example.com",
        "phone": "+91 9876543210",
        "address": "12 Test Street, Kolkata",
        "registration_number": "REG-12345",
        "notes": "Foundation test application",
        "document_types": "registration_certificate,identity_proof",
    }


class FoundationApiTests(unittest.TestCase):
    def setUp(self) -> None:
        store.reset_demo()
        storage_service.reset_demo()
        self.client = TestClient(main.app, raise_server_exceptions=False)

    def test_health_and_cors(self) -> None:
        response = self.client.get("/health")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["status"], "ok")

        allowed = self.client.options(
            "/profile",
            headers={
                "Origin": "http://localhost:5173",
                "Access-Control-Request-Method": "GET",
            },
        )
        self.assertEqual(allowed.status_code, 200)
        self.assertEqual(
            allowed.headers.get("access-control-allow-origin"),
            "http://localhost:5173",
        )

        blocked = self.client.options(
            "/profile",
            headers={
                "Origin": "https://evil.example",
                "Access-Control-Request-Method": "GET",
            },
        )
        self.assertNotIn("access-control-allow-origin", blocked.headers)

    def test_legacy_patient_flow_and_validation(self) -> None:
        patient = headers("patient-1")
        profile = self.client.put(
            "/profile",
            headers=patient,
            json={
                "name": "Patient One",
                "email": "patient@example.com",
                "phone": "+91 9876543210",
                "address": "Kolkata",
            },
        )
        self.assertEqual(profile.status_code, 200)
        self.assertEqual(profile.json()["name"], "Patient One")
        self.assertEqual(self.client.get("/profile", headers=patient).status_code, 200)

        appointment = self.client.post(
            "/appointments",
            headers=patient,
            json={
                "service": "doctors",
                "title": "Consultation",
                "subtitle": "Dr Test",
                "date": "2026-12-30",
                "time": "10:00 AM",
                "location": "Test Clinic",
                "price": "Rs 500",
            },
        )
        self.assertEqual(appointment.status_code, 201, appointment.text)
        appointment_id = appointment.json()["id"]
        self.assertEqual(appointment.json()["status"], "upcoming")

        listing = self.client.get("/appointments", headers=patient)
        self.assertEqual(listing.status_code, 200)
        self.assertEqual(len(listing.json()), 1)

        cancelled = self.client.patch(
            f"/appointments/{appointment_id}/cancel", headers=patient
        )
        self.assertEqual(cancelled.status_code, 200)
        self.assertEqual(cancelled.json()["status"], "cancelled")

        notifications = self.client.get("/notifications", headers=patient)
        self.assertEqual(notifications.status_code, 200)
        self.assertEqual(len(notifications.json()), 1)

        invalid_order = self.client.post(
            "/medicine-orders",
            headers=patient,
            json={
                "medicineName": "Test",
                "price": "10",
                "quantity": 0,
                "customerName": "A",
                "phone": "+919876543210",
                "address": "Kolkata",
            },
        )
        self.assertEqual(invalid_order.status_code, 422)

    def test_provider_registration_validation(self) -> None:
        patient = headers("applicant-1")

        bad_type = self.client.post(
            "/provider/applications",
            headers=patient,
            data=provider_form("admin"),
            files=[("files", ("doc.jpg", JPEG_BYTES, "image/jpeg"))],
        )
        self.assertEqual(bad_type.status_code, 422)

        bad_doc = self.client.post(
            "/provider/applications",
            headers=patient,
            data=provider_form(),
            files=[
                ("files", ("doc.jpg", b"not an image", "image/jpeg")),
                ("files", ("id.pdf", PDF_BYTES, "application/pdf")),
            ],
        )
        self.assertEqual(bad_doc.status_code, 400)

        too_large = self.client.post(
            "/provider/applications",
            headers=patient,
            data=provider_form(),
            files=[
                ("files", ("big.jpg", JPEG_BYTES + b"0" * (10 * 1024 * 1024), "image/jpeg")),
                ("files", ("id.pdf", PDF_BYTES, "application/pdf")),
            ],
        )
        self.assertEqual(too_large.status_code, 413)

    def test_provider_apply_approve_and_document_download(self) -> None:
        applicant_uid = "applicant-2"
        patient = headers(applicant_uid)
        submitted = self.client.post(
            "/provider/applications",
            headers=patient,
            data=provider_form("doctor"),
            files=[
                ("files", ("certificate.jpg", JPEG_BYTES, "image/jpeg")),
                ("files", ("identity.pdf", PDF_BYTES, "application/pdf")),
            ],
        )
        self.assertEqual(submitted.status_code, 201, submitted.text)
        body = submitted.json()
        self.assertEqual(body["application"]["status"], "pending")
        self.assertEqual(body["account"]["providerStatus"], "pending")
        self.assertEqual(body["account"]["role"], "patient")
        self.assertEqual(len(body["application"]["documents"]), 2)

        own = self.client.get("/provider/applications/me", headers=patient)
        self.assertEqual(own.status_code, 200)
        self.assertEqual(own.json()["application"]["status"], "pending")
        self.assertEqual(self.client.get("/account/me", headers=patient).json()["role"], "patient")

        duplicate = self.client.post(
            "/provider/applications",
            headers=patient,
            data=provider_form("doctor"),
            files=[("files", ("certificate.jpg", JPEG_BYTES, "image/jpeg"))],
        )
        self.assertEqual(duplicate.status_code, 409)

        forbidden = self.client.get("/admin/provider-applications", headers=patient)
        self.assertEqual(forbidden.status_code, 403)

        admin = headers("admin-1", "admin")
        listed = self.client.get(
            "/admin/provider-applications?status=pending", headers=admin
        )
        self.assertEqual(listed.status_code, 200)
        self.assertEqual(len(listed.json()), 1)
        doc_id = listed.json()[0]["documents"][0]["id"]

        downloaded = self.client.get(
            f"/admin/provider-applications/{applicant_uid}/documents/{doc_id}",
            headers=admin,
        )
        self.assertEqual(downloaded.status_code, 200)
        self.assertEqual(downloaded.content, JPEG_BYTES)
        self.assertEqual(downloaded.headers["content-type"], "image/jpeg")

        approved = self.client.post(
            f"/admin/provider-applications/{applicant_uid}/approve", headers=admin
        )
        self.assertEqual(approved.status_code, 200, approved.text)
        self.assertEqual(approved.json()["application"]["status"], "approved")

        provider_headers = {"X-Demo-User": applicant_uid}
        account = self.client.get("/account/me", headers=provider_headers)
        self.assertEqual(account.status_code, 200)
        self.assertEqual(account.json()["role"], "doctor")
        self.assertEqual(account.json()["providerStatus"], "approved")
        self.assertEqual(
            store.get_doc(("doctors", applicant_uid))["verificationStatus"],
            "approved",
        )

        again = self.client.post(
            "/provider/applications",
            headers=provider_headers,
            data=provider_form("doctor"),
            files=[
                ("files", ("certificate.jpg", JPEG_BYTES, "image/jpeg")),
                ("files", ("identity.pdf", PDF_BYTES, "application/pdf")),
            ],
        )
        self.assertEqual(again.status_code, 409)

    def test_rejection_and_resubmission(self) -> None:
        uid = "applicant-3"
        patient = headers(uid)
        self.assertEqual(
            self.client.post(
                "/provider/applications",
                headers=patient,
                data=provider_form("pharmacy"),
                files=[
                    ("files", ("licence.jpg", JPEG_BYTES, "image/jpeg")),
                    ("files", ("identity.jpg", JPEG_BYTES, "image/jpeg")),
                ],
            ).status_code,
            201,
        )
        admin = headers("admin-2", "admin")
        short_reason = self.client.post(
            f"/admin/provider-applications/{uid}/reject",
            headers=admin,
            json={"reason": "no"},
        )
        self.assertEqual(short_reason.status_code, 422)

        rejected = self.client.post(
            f"/admin/provider-applications/{uid}/reject",
            headers=admin,
            json={"reason": "Document image is unreadable."},
        )
        self.assertEqual(rejected.status_code, 200)
        self.assertEqual(rejected.json()["application"]["status"], "rejected")
        self.assertEqual(
            rejected.json()["application"]["rejectionReason"],
            "Document image is unreadable.",
        )

        account = self.client.get("/account/me", headers=patient).json()
        self.assertEqual(account["role"], "patient")
        self.assertEqual(account["providerStatus"], "rejected")

        resubmitted = self.client.post(
            "/provider/applications",
            headers=patient,
            data=provider_form("pharmacy"),
            files=[
                ("files", ("licence.jpg", JPEG_BYTES, "image/jpeg")),
                ("files", ("identity.jpg", JPEG_BYTES, "image/jpeg")),
            ],
        )
        self.assertEqual(resubmitted.status_code, 201)

        suspended = self.client.post(
            f"/admin/users/{uid}/suspend",
            headers=admin,
            json={"reason": "Repeated unreadable documents."},
        )
        self.assertEqual(suspended.status_code, 200)
        self.assertEqual(
            store.get_doc(("provider_applications", uid))["status"],
            "suspended",
        )
        self.assertEqual(
            self.client.get("/account/me", headers=patient).status_code, 403
        )

    def test_prescription_upload_validation(self) -> None:
        patient = headers("patient-2")
        spoofed = self.client.post(
            "/analyze-prescription",
            headers=patient,
            files={"file": ("fake.png", b"not an image", "image/png")},
            data={"medicine_name": "Test"},
        )
        self.assertEqual(spoofed.status_code, 400)

        valid_without_key = self.client.post(
            "/analyze-prescription",
            headers=patient,
            files={"file": ("scan.png", PNG_BYTES, "image/png")},
            data={"medicine_name": "Test"},
        )
        self.assertEqual(valid_without_key.status_code, 500)
        self.assertIn("not configured", valid_without_key.json()["detail"])

    def _approve_doctor(self, uid: str = "doctor-1") -> dict[str, str]:
        submitted = self.client.post(
            "/provider/applications",
            headers=headers(uid),
            data=provider_form("doctor"),
            files=[
                ("files", ("certificate.jpg", JPEG_BYTES, "image/jpeg")),
                ("files", ("identity.pdf", PDF_BYTES, "application/pdf")),
            ],
        )
        self.assertEqual(submitted.status_code, 201, submitted.text)
        approved = self.client.post(
            f"/admin/provider-applications/{uid}/approve",
            headers=headers("admin-doctors", "admin"),
        )
        self.assertEqual(approved.status_code, 200, approved.text)
        return {"X-Demo-User": uid}

    def _approve_hospital(self, uid: str = "hospital-1") -> dict[str, str]:
        submitted = self.client.post(
            "/provider/applications",
            headers=headers(uid),
            data={
                **provider_form("hospital"),
                "contact_name": "Hospital Administrator",
                "business_name": "Test Hospital",
                "address": "45 Health Road, Kolkata",
            },
            files=[
                ("files", ("registration.pdf", PDF_BYTES, "application/pdf")),
                ("files", ("identity.jpg", JPEG_BYTES, "image/jpeg")),
            ],
        )
        self.assertEqual(submitted.status_code, 201, submitted.text)
        approved = self.client.post(
            f"/admin/provider-applications/{uid}/approve",
            headers=headers("admin-hospitals", "admin"),
        )
        self.assertEqual(approved.status_code, 200, approved.text)
        return {"X-Demo-User": uid}

    def test_hospital_directory_and_profile_management(self) -> None:
        patient = headers("patient-hosp-1")
        empty = self.client.get("/hospitals", headers=patient)
        self.assertEqual(empty.status_code, 200)
        self.assertEqual(empty.json()["hospitals"], [])

        hospital_headers = self._approve_hospital("hospital-1")
        self.assertEqual(
            self.client.get(
                "/provider/hospital/profile", headers=patient
            ).status_code,
            403,
        )
        self.assertEqual(
            self.client.get(
                "/provider/hospital/profile", headers=headers("other", "doctor")
            ).status_code,
            403,
        )

        payload = {
            "name": "Test Multispeciality Hospital",
            "hospitalType": "Private",
            "contactName": "Hospital Administrator",
            "phone": "+91 9876543210",
            "address": "45 Health Road, Kolkata",
            "bio": "Multi-speciality care with 24x7 emergency support.",
            "facilities": ["Emergency", "ICU", "Pharmacy", "icu"],
            "specialties": ["Cardiology", "Orthopedics", "cardiology"],
            "totalBeds": 120,
            "availableBeds": 30,
            "emergencyAvailable": True,
            "consultationFee": 500,
            "availableSlots": ["09:00 AM", "11:00 AM", "09:00 AM"],
            "acceptingPatients": True,
        }
        invalid_beds = self.client.put(
            "/provider/hospital/profile",
            headers=hospital_headers,
            json={**payload, "availableBeds": 150},
        )
        self.assertEqual(invalid_beds.status_code, 422)
        invalid_type = self.client.put(
            "/provider/hospital/profile",
            headers=hospital_headers,
            json={**payload, "hospitalType": "Unknown"},
        )
        self.assertEqual(invalid_type.status_code, 422)

        updated = self.client.put(
            "/provider/hospital/profile",
            headers=hospital_headers,
            json=payload,
        )
        self.assertEqual(updated.status_code, 200, updated.text)
        body = updated.json()
        self.assertEqual(body["name"], "Test Multispeciality Hospital")
        self.assertEqual(body["hospitalType"], "Private")
        self.assertEqual(body["facilities"], ["Emergency", "ICU", "Pharmacy"])
        self.assertEqual(body["specialties"], ["Cardiology", "Orthopedics"])
        self.assertEqual(body["availableSlots"], ["09:00 AM", "11:00 AM"])
        self.assertEqual(body["availableBeds"], 30)
        self.assertEqual(body["email"], "provider@example.com")
        self.assertEqual(body["contactName"], "Hospital Administrator")

        listed = self.client.get("/hospitals", headers=patient)
        self.assertEqual(listed.status_code, 200)
        listed_body = listed.json()
        self.assertEqual(len(listed_body["hospitals"]), 1)
        self.assertEqual(listed_body["hospitalTypes"], ["Private"])
        item = listed_body["hospitals"][0]
        self.assertEqual(item["uid"], "hospital-1")
        self.assertEqual(item["name"], "Test Multispeciality Hospital")
        self.assertTrue(item["verified"])
        self.assertTrue(item["emergencyAvailable"])
        self.assertNotIn("email", item)
        self.assertNotIn("registrationNumber", item)
        self.assertNotIn("contactName", item)

        searched = self.client.get("/hospitals?q=emergency", headers=patient)
        self.assertEqual(len(searched.json()["hospitals"]), 1)
        filtered = self.client.get(
            "/hospitals?hospitalType=private", headers=patient
        )
        self.assertEqual(len(filtered.json()["hospitals"]), 1)
        none = self.client.get(
            "/hospitals?hospitalType=Government", headers=patient
        )
        self.assertEqual(none.json()["hospitals"], [])

        detail = self.client.get("/hospitals/hospital-1", headers=patient)
        self.assertEqual(detail.status_code, 200)
        self.assertEqual(detail.json()["totalBeds"], 120)
        self.assertEqual(
            self.client.get("/hospitals/unknown", headers=patient).status_code,
            404,
        )

        self.client.post(
            "/admin/users/hospital-1/suspend",
            headers=headers("admin-hospitals", "admin"),
            json={"reason": "Licence verification expired."},
        )
        hidden = self.client.get("/hospitals", headers=patient)
        self.assertEqual(hidden.json()["hospitals"], [])

    def test_hospital_appointment_booking_and_status(self) -> None:
        hospital_headers = self._approve_hospital("hospital-2")
        patient = headers("patient-hosp-2")
        self.client.put(
            "/profile",
            headers=patient,
            json={
                "name": "Patient Three",
                "email": "patient3@example.com",
                "phone": "+91 9876543210",
                "address": "Kolkata",
            },
        )
        profile = {
            "name": "Test Hospital Two",
            "hospitalType": "Trust",
            "contactName": "Hospital Administrator",
            "phone": "+91 9876543210",
            "address": "45 Health Road, Kolkata",
            "bio": "Trust hospital.",
            "facilities": ["Emergency", "ICU"],
            "specialties": ["General Medicine"],
            "totalBeds": 80,
            "availableBeds": 12,
            "emergencyAvailable": True,
            "consultationFee": 400,
            "availableSlots": ["10:00 AM", "12:00 PM"],
            "acceptingPatients": True,
        }
        updated = self.client.put(
            "/provider/hospital/profile", headers=hospital_headers, json=profile
        )
        self.assertEqual(updated.status_code, 200, updated.text)

        payload = {
            "service": "hospitals",
            "title": "Test Hospital Two",
            "subtitle": "OPD appointment",
            "date": "2026-12-30",
            "time": "10:00 AM",
            "location": "Test Hospital Two - 45 Health Road",
            "price": "Rs. 400",
            "providerId": "hospital-2",
        }
        unpublished = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "time": "11:15 AM"},
        )
        self.assertEqual(unpublished.status_code, 422)

        wrong_service = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "service": "tests"},
        )
        self.assertEqual(wrong_service.status_code, 422)

        booked = self.client.post("/appointments", headers=patient, json=payload)
        self.assertEqual(booked.status_code, 201, booked.text)
        appointment_id = booked.json()["id"]
        duplicate = self.client.post("/appointments", headers=patient, json=payload)
        self.assertEqual(duplicate.status_code, 409)

        self.assertEqual(
            self.client.get(
                "/provider/hospital/appointments", headers=patient
            ).status_code,
            403,
        )
        hospital_list = self.client.get(
            "/provider/hospital/appointments", headers=hospital_headers
        )
        self.assertEqual(hospital_list.status_code, 200)
        self.assertEqual(len(hospital_list.json()), 1)
        item = hospital_list.json()[0]
        self.assertEqual(item["id"], appointment_id)
        self.assertEqual(item["patientName"], "Patient Three")
        self.assertEqual(item["patientPhone"], "+91 9876543210")
        self.assertEqual(item["status"], "upcoming")

        completed = self.client.patch(
            f"/provider/hospital/appointments/{appointment_id}/status",
            headers=hospital_headers,
            json={"status": "completed"},
        )
        self.assertEqual(completed.status_code, 200, completed.text)
        self.assertEqual(completed.json()["status"], "completed")
        patient_list = self.client.get("/appointments", headers=patient).json()
        self.assertEqual(patient_list[0]["status"], "completed")

        second = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "date": "2026-12-31"},
        )
        self.assertEqual(second.status_code, 201)
        second_id = second.json()["id"]
        cancelled = self.client.patch(
            f"/appointments/{second_id}/cancel", headers=patient
        )
        self.assertEqual(cancelled.status_code, 200)
        hospital_items = self.client.get(
            "/provider/hospital/appointments", headers=hospital_headers
        ).json()
        by_id = {entry["id"]: entry for entry in hospital_items}
        self.assertEqual(by_id[second_id]["status"], "cancelled")

        paused = self.client.put(
            "/provider/hospital/profile",
            headers=hospital_headers,
            json={**profile, "acceptingPatients": False},
        )
        self.assertEqual(paused.status_code, 200)
        blocked = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "date": "2027-01-02"},
        )
        self.assertEqual(blocked.status_code, 409)

        self.client.post(
            "/admin/users/hospital-2/suspend",
            headers=headers("admin-hospitals", "admin"),
            json={"reason": "Licence verification expired."},
        )
        hidden_booking = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "date": "2027-01-03"},
        )
        self.assertEqual(hidden_booking.status_code, 404)

    def _approve_pharmacy(self, uid: str = "pharmacy-1") -> dict[str, str]:
        submitted = self.client.post(
            "/provider/applications",
            headers=headers(uid),
            data={
                **provider_form("pharmacy"),
                "contact_name": "Pharmacy Manager",
                "business_name": "Test Pharmacy",
                "address": "18 Market Road, Kolkata",
            },
            files=[
                ("files", ("licence.pdf", PDF_BYTES, "application/pdf")),
                ("files", ("identity.jpg", JPEG_BYTES, "image/jpeg")),
            ],
        )
        self.assertEqual(submitted.status_code, 201, submitted.text)
        approved = self.client.post(
            f"/admin/provider-applications/{uid}/approve",
            headers=headers("admin-pharmacy", "admin"),
        )
        self.assertEqual(approved.status_code, 200, approved.text)
        return {"X-Demo-User": uid}

    def test_pharmacy_directory_and_profile_management(self) -> None:
        patient = headers("patient-pharm-1")
        empty = self.client.get("/pharmacies", headers=patient)
        self.assertEqual(empty.status_code, 200)
        self.assertEqual(empty.json()["pharmacies"], [])

        pharmacy_headers = self._approve_pharmacy("pharmacy-1")
        self.assertEqual(
            self.client.get(
                "/provider/pharmacy/profile", headers=patient
            ).status_code,
            403,
        )
        self.assertEqual(
            self.client.get(
                "/provider/pharmacy/profile", headers=headers("other", "doctor")
            ).status_code,
            403,
        )

        payload = {
            "name": "Test Wellness Pharmacy",
            "phone": "+91 9876543210",
            "address": "18 Market Road, Kolkata",
            "bio": "Neighbourhood pharmacy with home delivery.",
            "deliveryAvailable": True,
            "deliveryRadiusKm": 6,
            "openingHours": "08:00 AM - 10:00 PM",
            "acceptingOrders": True,
        }
        invalid_radius = self.client.put(
            "/provider/pharmacy/profile",
            headers=pharmacy_headers,
            json={**payload, "deliveryRadiusKm": 150},
        )
        self.assertEqual(invalid_radius.status_code, 422)
        invalid_phone = self.client.put(
            "/provider/pharmacy/profile",
            headers=pharmacy_headers,
            json={**payload, "phone": "abc"},
        )
        self.assertEqual(invalid_phone.status_code, 422)

        updated = self.client.put(
            "/provider/pharmacy/profile",
            headers=pharmacy_headers,
            json=payload,
        )
        self.assertEqual(updated.status_code, 200, updated.text)
        body = updated.json()
        self.assertEqual(body["name"], "Test Wellness Pharmacy")
        self.assertTrue(body["deliveryAvailable"])
        self.assertEqual(body["deliveryRadiusKm"], 6)
        self.assertEqual(body["openingHours"], "08:00 AM - 10:00 PM")
        self.assertEqual(body["email"], "provider@example.com")
        self.assertEqual(body["registrationNumber"], "REG-12345")
        self.assertEqual(body["medicineCount"], 0)

        listed = self.client.get("/pharmacies", headers=patient)
        self.assertEqual(listed.status_code, 200, listed.text)
        items = listed.json()["pharmacies"]
        self.assertEqual(len(items), 1)
        public = items[0]
        self.assertEqual(public["uid"], "pharmacy-1")
        self.assertEqual(public["name"], "Test Wellness Pharmacy")
        self.assertTrue(public["verified"])
        self.assertTrue(public["acceptingOrders"])
        self.assertNotIn("email", public)
        self.assertNotIn("registrationNumber", public)

        self.assertEqual(
            len(
                self.client.get(
                    "/pharmacies?q=delivery", headers=patient
                ).json()["pharmacies"]
            ),
            1,
        )
        self.assertEqual(
            self.client.get(
                "/pharmacies?q=unknown", headers=patient
            ).json()["pharmacies"],
            [],
        )

        detail = self.client.get("/pharmacies/pharmacy-1", headers=patient)
        self.assertEqual(detail.status_code, 200)
        self.assertEqual(detail.json()["medicines"], [])
        self.assertEqual(
            self.client.get("/pharmacies/unknown", headers=patient).status_code,
            404,
        )

        self.client.post(
            "/admin/users/pharmacy-1/suspend",
            headers=headers("admin-pharmacy", "admin"),
            json={"reason": "Pharmacy licence suspended."},
        )
        hidden = self.client.get("/pharmacies", headers=patient)
        self.assertEqual(hidden.json()["pharmacies"], [])
        self.assertEqual(
            self.client.get(
                "/pharmacies/pharmacy-1", headers=patient
            ).status_code,
            404,
        )

    def test_pharmacy_inventory_and_order_flow(self) -> None:
        pharmacy_headers = self._approve_pharmacy("pharmacy-2")
        patient = headers("patient-pharm-2")
        self.client.put(
            "/profile",
            headers=patient,
            json={
                "name": "Patient Pharmacy",
                "email": "patient-pharmacy@example.com",
                "phone": "+91 9876543210",
                "address": "24 Park Street, Kolkata",
            },
        )
        profile = self.client.put(
            "/provider/pharmacy/profile",
            headers=pharmacy_headers,
            json={
                "name": "Test Pharmacy Two",
                "phone": "+91 9876543210",
                "address": "18 Market Road, Kolkata",
                "bio": "Trusted pharmacy.",
                "deliveryAvailable": True,
                "deliveryRadiusKm": 5,
                "openingHours": "24x7",
                "acceptingOrders": True,
            },
        )
        self.assertEqual(profile.status_code, 200, profile.text)

        self.assertEqual(
            self.client.get(
                "/provider/pharmacy/medicines", headers=patient
            ).status_code,
            403,
        )
        invalid_medicine = self.client.post(
            "/provider/pharmacy/medicines",
            headers=pharmacy_headers,
            json={
                "name": "Free Tablets",
                "category": "Fever",
                "priceRupees": 0,
                "stock": 5,
            },
        )
        self.assertEqual(invalid_medicine.status_code, 422)

        created = self.client.post(
            "/provider/pharmacy/medicines",
            headers=pharmacy_headers,
            json={
                "name": "Paracetamol 650 mg",
                "description": "Fever and pain relief",
                "category": "Fever",
                "priceRupees": 35,
                "stock": 10,
                "inStock": True,
                "requiresPrescription": False,
                "unitLabel": "strip",
            },
        )
        self.assertEqual(created.status_code, 201, created.text)
        paracetamol = created.json()
        paracetamol_id = paracetamol["id"]
        self.assertEqual(paracetamol["stock"], 10)
        self.assertTrue(paracetamol["inStockFlag"])

        rx_created = self.client.post(
            "/provider/pharmacy/medicines",
            headers=pharmacy_headers,
            json={
                "name": "Amoxicillin 500 mg",
                "description": "Antibiotic capsule",
                "category": "Antibiotics",
                "priceRupees": 95,
                "stock": 4,
                "inStock": True,
                "requiresPrescription": True,
                "unitLabel": "strip",
            },
        )
        self.assertEqual(rx_created.status_code, 201, rx_created.text)
        rx_id = rx_created.json()["id"]

        out_created = self.client.post(
            "/provider/pharmacy/medicines",
            headers=pharmacy_headers,
            json={
                "name": "Digital BP Monitor",
                "description": "Home BP monitor",
                "category": "Devices",
                "priceRupees": 1299,
                "stock": 0,
                "inStock": True,
                "requiresPrescription": False,
                "unitLabel": "device",
            },
        )
        self.assertEqual(out_created.status_code, 201, out_created.text)
        out_id = out_created.json()["id"]

        updated = self.client.put(
            f"/provider/pharmacy/medicines/{out_id}",
            headers=pharmacy_headers,
            json={
                "name": "Digital BP Monitor",
                "description": "Home BP monitor",
                "category": "Devices",
                "priceRupees": 1399,
                "stock": 0,
                "inStock": False,
                "requiresPrescription": False,
                "unitLabel": "device",
            },
        )
        self.assertEqual(updated.status_code, 200, updated.text)
        self.assertFalse(updated.json()["inStockFlag"])
        self.assertEqual(updated.json()["priceRupees"], 1399)
        self.assertEqual(
            self.client.put(
                "/provider/pharmacy/medicines/missing",
                headers=pharmacy_headers,
                json={
                    "name": "Missing",
                    "category": "Other",
                    "priceRupees": 10,
                    "stock": 1,
                },
            ).status_code,
            404,
        )

        detail = self.client.get("/pharmacies/pharmacy-2", headers=patient)
        self.assertEqual(detail.status_code, 200, detail.text)
        detail_body = detail.json()
        self.assertEqual(detail_body["medicineCount"], 3)
        self.assertEqual(detail_body["inStockMedicineCount"], 2)
        public_meds = {item["id"]: item for item in detail_body["medicines"]}
        self.assertEqual(public_meds[paracetamol_id]["priceRupees"], 35)
        self.assertTrue(public_meds[paracetamol_id]["inStock"])
        self.assertNotIn("stock", public_meds[paracetamol_id])
        self.assertNotIn("stock", public_meds[paracetamol_id])
        self.assertFalse(public_meds[out_id]["inStock"])
        self.assertTrue(public_meds[rx_id]["requiresPrescription"])

        order_payload = {
            "medicineName": "Client Supplied Name",
            "price": "Rs. 1",
            "quantity": 2,
            "customerName": "Patient Pharmacy",
            "phone": "+91 9876543210",
            "address": "24 Park Street, Kolkata",
            "providerId": "pharmacy-2",
            "medicineId": paracetamol_id,
        }
        booked = self.client.post(
            "/medicine-orders", headers=patient, json=order_payload
        )
        self.assertEqual(booked.status_code, 201, booked.text)
        order = booked.json()
        self.assertEqual(order["medicineName"], "Paracetamol 650 mg")
        self.assertEqual(order["price"], "Rs. 35")
        self.assertEqual(order["status"], "placed")
        self.assertEqual(order["providerId"], "pharmacy-2")
        order_id = order["id"]

        private_meds = self.client.get(
            "/provider/pharmacy/medicines", headers=pharmacy_headers
        ).json()
        by_id = {item["id"]: item for item in private_meds}
        self.assertEqual(by_id[paracetamol_id]["stock"], 8)

        too_many = self.client.post(
            "/medicine-orders",
            headers=patient,
            json={**order_payload, "quantity": 20},
        )
        self.assertEqual(too_many.status_code, 409)

        out_of_stock = self.client.post(
            "/medicine-orders",
            headers=patient,
            json={**order_payload, "medicineId": out_id, "quantity": 1},
        )
        self.assertEqual(out_of_stock.status_code, 409)

        missing_medicine = self.client.post(
            "/medicine-orders",
            headers=patient,
            json={**order_payload, "medicineId": "missing"},
        )
        self.assertEqual(missing_medicine.status_code, 404)

        no_medicine = self.client.post(
            "/medicine-orders",
            headers=patient,
            json={k: v for k, v in order_payload.items() if k != "medicineId"},
        )
        self.assertEqual(no_medicine.status_code, 422)

        no_provider = self.client.post(
            "/medicine-orders",
            headers=patient,
            json={k: v for k, v in order_payload.items() if k != "providerId"},
        )
        self.assertEqual(no_provider.status_code, 422)

        rx_payload = {
            **order_payload,
            "medicineId": rx_id,
            "quantity": 1,
            "requiresPrescription": False,
        }
        no_rx = self.client.post(
            "/medicine-orders", headers=patient, json=rx_payload
        )
        self.assertEqual(no_rx.status_code, 422)
        wrong_rx = self.client.post(
            "/medicine-orders",
            headers=patient,
            json={
                **rx_payload,
                "prescriptionName": "scan.png",
                "prescriptionPath": "users/someone-else/prescriptions/scan.png",
            },
        )
        self.assertEqual(wrong_rx.status_code, 422)
        valid_rx = self.client.post(
            "/medicine-orders",
            headers=patient,
            json={
                **rx_payload,
                "prescriptionName": "scan.png",
                "prescriptionPath": "users/patient-pharm-2/prescriptions/scan.png",
            },
        )
        self.assertEqual(valid_rx.status_code, 201, valid_rx.text)
        rx_order_id = valid_rx.json()["id"]

        pharmacy_orders = self.client.get(
            "/provider/pharmacy/orders", headers=pharmacy_headers
        )
        self.assertEqual(pharmacy_orders.status_code, 200, pharmacy_orders.text)
        self.assertEqual(len(pharmacy_orders.json()), 2)
        order_by_id = {item["id"]: item for item in pharmacy_orders.json()}
        self.assertEqual(order_by_id[order_id]["patientName"], "Patient Pharmacy")
        self.assertEqual(order_by_id[order_id]["providerName"], "Test Pharmacy Two")
        self.assertEqual(
            self.client.get(
                "/provider/pharmacy/orders", headers=patient
            ).status_code,
            403,
        )

        for status in ["confirmed", "packed", "outForDelivery", "delivered"]:
            response = self.client.patch(
                f"/provider/pharmacy/orders/{order_id}/status",
                headers=pharmacy_headers,
                json={"status": status},
            )
            self.assertEqual(response.status_code, 200, response.text)
            self.assertEqual(response.json()["status"], status)
            patient_orders = {
                item["id"]: item
                for item in self.client.get(
                    "/medicine-orders", headers=patient
                ).json()
            }
            self.assertEqual(patient_orders[order_id]["status"], status)
        closed = self.client.patch(
            f"/provider/pharmacy/orders/{order_id}/status",
            headers=pharmacy_headers,
            json={"status": "cancelled"},
        )
        self.assertEqual(closed.status_code, 409)

        cancel_rx = self.client.patch(
            f"/provider/pharmacy/orders/{rx_order_id}/status",
            headers=pharmacy_headers,
            json={"status": "cancelled"},
        )
        self.assertEqual(cancel_rx.status_code, 200, cancel_rx.text)
        self.assertEqual(cancel_rx.json()["status"], "cancelled")
        private_meds = {
            item["id"]: item
            for item in self.client.get(
                "/provider/pharmacy/medicines", headers=pharmacy_headers
            ).json()
        }
        self.assertEqual(private_meds[rx_id]["stock"], 4)

        third = self.client.post(
            "/medicine-orders", headers=patient, json=order_payload
        )
        self.assertEqual(third.status_code, 201, third.text)
        third_id = third.json()["id"]
        patient_cancel = self.client.patch(
            f"/medicine-orders/{third_id}/cancel", headers=patient
        )
        self.assertEqual(patient_cancel.status_code, 200)
        pharmacy_orders = {
            item["id"]: item
            for item in self.client.get(
                "/provider/pharmacy/orders", headers=pharmacy_headers
            ).json()
        }
        self.assertEqual(pharmacy_orders[third_id]["status"], "cancelled")
        private_meds = {
            item["id"]: item
            for item in self.client.get(
                "/provider/pharmacy/medicines", headers=pharmacy_headers
            ).json()
        }
        self.assertEqual(private_meds[paracetamol_id]["stock"], 8)

        paused = self.client.put(
            "/provider/pharmacy/profile",
            headers=pharmacy_headers,
            json={
                "name": "Test Pharmacy Two",
                "phone": "+91 9876543210",
                "address": "18 Market Road, Kolkata",
                "bio": "Trusted pharmacy.",
                "deliveryAvailable": True,
                "deliveryRadiusKm": 5,
                "openingHours": "24x7",
                "acceptingOrders": False,
            },
        )
        self.assertEqual(paused.status_code, 200)
        blocked = self.client.post(
            "/medicine-orders", headers=patient, json=order_payload
        )
        self.assertEqual(blocked.status_code, 409)

        deleted = self.client.delete(
            f"/provider/pharmacy/medicines/{out_id}",
            headers=pharmacy_headers,
        )
        self.assertEqual(deleted.status_code, 200)
        self.assertEqual(deleted.json(), {"deleted": True})
        self.assertEqual(
            self.client.delete(
                f"/provider/pharmacy/medicines/{out_id}",
                headers=pharmacy_headers,
            ).status_code,
            404,
        )

        self.client.post(
            "/admin/users/pharmacy-2/suspend",
            headers=headers("admin-pharmacy", "admin"),
            json={"reason": "Pharmacy licence suspended."},
        )
        hidden_order = self.client.post(
            "/medicine-orders", headers=patient, json=order_payload
        )
        self.assertEqual(hidden_order.status_code, 404)

    def test_doctor_directory_and_profile_management(self) -> None:
        patient = headers("patient-doc-1")
        empty = self.client.get("/doctors", headers=patient)
        self.assertEqual(empty.status_code, 200)
        self.assertEqual(empty.json()["doctors"], [])

        doctor_headers = self._approve_doctor("doctor-1")
        self.assertEqual(
            self.client.get("/provider/doctor/profile", headers=patient).status_code,
            403,
        )
        self.assertEqual(
            self.client.get(
                "/provider/doctor/profile", headers=headers("unapproved", "doctor")
            ).status_code,
            403,
        )

        update_payload = {
            "name": "Dr Test Person",
            "clinicName": "Test Clinic",
            "specialization": "Cardiology",
            "qualification": "MBBS, MD (Cardiology)",
            "experienceYears": 12,
            "consultationFee": 650,
            "bio": "Heart care and preventive cardiology.",
            "languages": ["English", "Hindi", "english"],
            "clinicAddress": "12 Test Street, Kolkata",
            "availableSlots": ["09:00 AM", "10:30 AM", "09:00 AM"],
            "acceptingPatients": True,
        }
        bad_slots = self.client.put(
            "/provider/doctor/profile",
            headers=doctor_headers,
            json={**update_payload, "availableSlots": ["9am"]},
        )
        self.assertEqual(bad_slots.status_code, 422)

        updated = self.client.put(
            "/provider/doctor/profile",
            headers=doctor_headers,
            json=update_payload,
        )
        self.assertEqual(updated.status_code, 200, updated.text)
        body = updated.json()
        self.assertEqual(body["specialization"], "Cardiology")
        self.assertEqual(body["languages"], ["English", "Hindi"])
        self.assertEqual(body["availableSlots"], ["09:00 AM", "10:30 AM"])
        self.assertEqual(body["consultationFee"], 650)
        self.assertEqual(body["email"], "provider@example.com")

        listed = self.client.get("/doctors", headers=patient)
        self.assertEqual(listed.status_code, 200)
        listed_body = listed.json()
        self.assertEqual(len(listed_body["doctors"]), 1)
        self.assertEqual(listed_body["specializations"], ["Cardiology"])
        card = listed_body["doctors"][0]
        self.assertEqual(card["uid"], "doctor-1")
        self.assertEqual(card["name"], "Dr Test Person")
        self.assertEqual(card["clinicName"], "Test Clinic")
        self.assertTrue(card["verified"])
        self.assertNotIn("email", card)
        self.assertNotIn("registrationNumber", card)

        searched = self.client.get("/doctors?q=heart", headers=patient)
        self.assertEqual(len(searched.json()["doctors"]), 1)
        filtered = self.client.get(
            "/doctors?specialization=cardiology", headers=patient
        )
        self.assertEqual(len(filtered.json()["doctors"]), 1)
        none = self.client.get(
            "/doctors?specialization=Dermatology", headers=patient
        )
        self.assertEqual(none.json()["doctors"], [])

        detail = self.client.get("/doctors/doctor-1", headers=patient)
        self.assertEqual(detail.status_code, 200)
        self.assertEqual(detail.json()["qualification"], "MBBS, MD (Cardiology)")
        self.assertEqual(
            self.client.get("/doctors/unknown", headers=patient).status_code, 404
        )

        self.client.post(
            "/admin/users/doctor-1/suspend",
            headers=headers("admin-doctors", "admin"),
            json={"reason": "Licence verification expired."},
        )
        hidden = self.client.get("/doctors", headers=patient)
        self.assertEqual(hidden.json()["doctors"], [])

    def test_doctor_appointment_booking_and_status(self) -> None:
        doctor_headers = self._approve_doctor("doctor-2")
        patient = headers("patient-doc-2")
        self.client.put(
            "/profile",
            headers=patient,
            json={
                "name": "Patient Two",
                "email": "patient2@example.com",
                "phone": "+91 9876543210",
                "address": "Kolkata",
            },
        )
        doctor_profile = {
            "name": "Dr Test Person",
            "clinicName": "Test Clinic",
            "specialization": "Cardiology",
            "qualification": "MBBS, MD (Cardiology)",
            "experienceYears": 12,
            "consultationFee": 650,
            "bio": "Heart care.",
            "languages": ["English", "Hindi"],
            "clinicAddress": "12 Test Street, Kolkata",
            "availableSlots": ["09:00 AM", "10:30 AM"],
            "acceptingPatients": True,
        }
        profile_updated = self.client.put(
            "/provider/doctor/profile",
            headers=doctor_headers,
            json=doctor_profile,
        )
        self.assertEqual(profile_updated.status_code, 200, profile_updated.text)

        unpublished = self.client.post(
            "/appointments",
            headers=patient,
            json={
                "service": "doctors",
                "title": "Dr Test Person",
                "subtitle": "Cardiology consultation",
                "date": "2026-12-30",
                "time": "11:15 AM",
                "location": "Test Clinic - 12 Test Street",
                "price": "Rs. 650",
                "providerId": "doctor-2",
            },
        )
        self.assertEqual(unpublished.status_code, 422)

        payload = {
            "service": "doctors",
            "title": "Dr Test Person",
            "subtitle": "Cardiology consultation",
            "date": "2026-12-30",
            "time": "10:30 AM",
            "location": "Test Clinic - 12 Test Street",
            "price": "Rs. 650",
            "providerId": "doctor-2",
        }
        booked = self.client.post("/appointments", headers=patient, json=payload)
        self.assertEqual(booked.status_code, 201, booked.text)
        self.assertEqual(booked.json()["providerId"], "doctor-2")
        appointment_id = booked.json()["id"]

        duplicate = self.client.post("/appointments", headers=patient, json=payload)
        self.assertEqual(duplicate.status_code, 409)

        bad_provider = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "providerId": "missing-doctor"},
        )
        self.assertEqual(bad_provider.status_code, 404)

        wrong_service = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "service": "tests"},
        )
        self.assertEqual(wrong_service.status_code, 422)

        self.assertEqual(
            self.client.get(
                "/provider/doctor/appointments", headers=patient
            ).status_code,
            403,
        )
        doctor_list = self.client.get(
            "/provider/doctor/appointments", headers=doctor_headers
        )
        self.assertEqual(doctor_list.status_code, 200)
        self.assertEqual(len(doctor_list.json()), 1)
        item = doctor_list.json()[0]
        self.assertEqual(item["id"], appointment_id)
        self.assertEqual(item["patientName"], "Patient Two")
        self.assertEqual(item["patientPhone"], "+91 9876543210")
        self.assertEqual(item["status"], "upcoming")

        invalid_status = self.client.patch(
            f"/provider/doctor/appointments/{appointment_id}/status",
            headers=doctor_headers,
            json={"status": "upcoming"},
        )
        self.assertEqual(invalid_status.status_code, 422)

        completed = self.client.patch(
            f"/provider/doctor/appointments/{appointment_id}/status",
            headers=doctor_headers,
            json={"status": "completed"},
        )
        self.assertEqual(completed.status_code, 200, completed.text)
        self.assertEqual(completed.json()["status"], "completed")
        patient_list = self.client.get("/appointments", headers=patient).json()
        self.assertEqual(patient_list[0]["status"], "completed")

        again = self.client.patch(
            f"/provider/doctor/appointments/{appointment_id}/status",
            headers=doctor_headers,
            json={"status": "cancelled"},
        )
        self.assertEqual(again.status_code, 409)

        second = self.client.post(
            "/appointments", headers=patient, json={**payload, "date": "2026-12-31"}
        )
        self.assertEqual(second.status_code, 201)
        second_id = second.json()["id"]
        cancelled = self.client.patch(
            f"/appointments/{second_id}/cancel", headers=patient
        )
        self.assertEqual(cancelled.status_code, 200)
        doctor_items = self.client.get(
            "/provider/doctor/appointments", headers=doctor_headers
        ).json()
        by_id = {entry["id"]: entry for entry in doctor_items}
        self.assertEqual(by_id[second_id]["status"], "cancelled")

        notifications = self.client.get(
            "/notifications", headers=doctor_headers
        ).json()
        titles = {entry["title"] for entry in notifications}
        self.assertIn("New appointment request", titles)
        self.assertIn("Appointment cancelled", titles)

        paused = self.client.put(
            "/provider/doctor/profile",
            headers=doctor_headers,
            json={**doctor_profile, "acceptingPatients": False},
        )
        self.assertEqual(paused.status_code, 200)
        blocked = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "date": "2027-01-02"},
        )
        self.assertEqual(blocked.status_code, 409)

    def _approve_nurse(self, uid: str = "nurse-1") -> dict[str, str]:
        submitted = self.client.post(
            "/provider/applications",
            headers=headers(uid),
            data={
                **provider_form("nurse"),
                "contact_name": "Sunita Devi",
                "business_name": "Home Care Nursing",
                "address": "22 Care Lane, Kolkata",
            },
            files=[
                ("files", ("certificate.pdf", PDF_BYTES, "application/pdf")),
                ("files", ("identity.jpg", JPEG_BYTES, "image/jpeg")),
            ],
        )
        self.assertEqual(submitted.status_code, 201, submitted.text)
        approved = self.client.post(
            f"/admin/provider-applications/{uid}/approve",
            headers=headers("admin-nurse", "admin"),
        )
        self.assertEqual(approved.status_code, 200, approved.text)
        return {"X-Demo-User": uid}

    def test_nurse_directory_and_profile_management(self) -> None:
        patient = headers("patient-nurse-1")
        empty = self.client.get("/nurses", headers=patient)
        self.assertEqual(empty.status_code, 200)
        self.assertEqual(empty.json()["nurses"], [])

        nurse_headers = self._approve_nurse("nurse-1")
        self.assertEqual(
            self.client.get(
                "/provider/nurse/profile", headers=patient
            ).status_code,
            403,
        )
        self.assertEqual(
            self.client.get(
                "/provider/nurse/profile", headers=headers("other", "doctor")
            ).status_code,
            403,
        )

        payload = {
            "name": "Sunita Devi",
            "agencyName": "Home Care Nursing",
            "qualification": "B.Sc Nursing, GNM",
            "services": ["Elder care", "Post-surgery care"],
            "experienceYears": 8,
            "dailyRate": 899,
            "bio": "Compassionate home nursing care.",
            "languages": ["Hindi", "English"],
            "serviceArea": "Salt Lake, Kolkata",
            "availableSlots": ["09:00 AM", "02:00 PM"],
            "acceptingPatients": True,
        }
        no_services = self.client.put(
            "/provider/nurse/profile",
            headers=nurse_headers,
            json={**payload, "services": []},
        )
        self.assertEqual(no_services.status_code, 422)
        bad_slot = self.client.put(
            "/provider/nurse/profile",
            headers=nurse_headers,
            json={**payload, "availableSlots": ["9am"]},
        )
        self.assertEqual(bad_slot.status_code, 422)
        bad_rate = self.client.put(
            "/provider/nurse/profile",
            headers=nurse_headers,
            json={**payload, "dailyRate": -5},
        )
        self.assertEqual(bad_rate.status_code, 422)

        updated = self.client.put(
            "/provider/nurse/profile",
            headers=nurse_headers,
            json=payload,
        )
        self.assertEqual(updated.status_code, 200, updated.text)
        body = updated.json()
        self.assertEqual(body["name"], "Sunita Devi")
        self.assertEqual(body["agencyName"], "Home Care Nursing")
        self.assertEqual(body["qualification"], "B.Sc Nursing, GNM")
        self.assertEqual(body["services"], ["Elder care", "Post-surgery care"])
        self.assertEqual(body["experienceYears"], 8)
        self.assertEqual(body["dailyRate"], 899)
        self.assertEqual(body["serviceArea"], "Salt Lake, Kolkata")
        self.assertEqual(body["email"], "provider@example.com")
        self.assertEqual(body["registrationNumber"], "REG-12345")

        listed = self.client.get("/nurses", headers=patient)
        self.assertEqual(listed.status_code, 200, listed.text)
        items = listed.json()["nurses"]
        self.assertEqual(len(items), 1)
        public = items[0]
        self.assertEqual(public["uid"], "nurse-1")
        self.assertEqual(public["name"], "Sunita Devi")
        self.assertTrue(public["verified"])
        self.assertEqual(listed.json()["services"], ["Elder care", "Post-surgery care"])
        self.assertNotIn("email", public)
        self.assertNotIn("registrationNumber", public)

        filtered = self.client.get("/nurses?service=Elder%20care", headers=patient)
        self.assertEqual(len(filtered.json()["nurses"]), 1)
        filtered_out = self.client.get("/nurses?service=Night%20care", headers=patient)
        self.assertEqual(filtered_out.json()["nurses"], [])
        self.assertEqual(
            len(self.client.get("/nurses?q=Hindi", headers=patient).json()["nurses"]),
            1,
        )
        self.assertEqual(
            self.client.get("/nurses?q=unknown", headers=patient).json()["nurses"],
            [],
        )

        detail = self.client.get("/nurses/nurse-1", headers=patient)
        self.assertEqual(detail.status_code, 200)
        self.assertEqual(detail.json()["dailyRate"], 899)
        self.assertEqual(
            self.client.get("/nurses/unknown", headers=patient).status_code,
            404,
        )

        self.client.post(
            "/admin/users/nurse-1/suspend",
            headers=headers("admin-nurse", "admin"),
            json={"reason": "Verification expired."},
        )
        hidden = self.client.get("/nurses", headers=patient)
        self.assertEqual(hidden.json()["nurses"], [])
        self.assertEqual(
            self.client.get("/nurses/nurse-1", headers=patient).status_code,
            404,
        )

    def test_nurse_appointment_booking_and_status(self) -> None:
        nurse_headers = self._approve_nurse("nurse-2")
        patient = headers("patient-nurse-2")
        self.client.put(
            "/profile",
            headers=patient,
            json={
                "name": "Patient Nurse",
                "email": "patient-nurse@example.com",
                "phone": "+91 9876543210",
                "address": "24 Park Street, Kolkata",
            },
        )
        nurse_profile = {
            "name": "Maya Patil",
            "agencyName": "Home Care Nursing",
            "qualification": "GNM",
            "services": ["Elder care", "Night care"],
            "experienceYears": 5,
            "dailyRate": 749,
            "bio": "Experienced home nurse.",
            "languages": ["Marathi", "Hindi"],
            "serviceArea": "24 Park Street, Kolkata",
            "availableSlots": ["08:00 AM", "08:00 PM"],
            "acceptingPatients": True,
        }
        updated = self.client.put(
            "/provider/nurse/profile",
            headers=nurse_headers,
            json=nurse_profile,
        )
        self.assertEqual(updated.status_code, 200, updated.text)

        unpublished = self.client.post(
            "/appointments",
            headers=patient,
            json={
                "service": "nurses",
                "title": "Maya Patil",
                "subtitle": "GNM - Elder care",
                "date": "2026-12-30",
                "time": "10:00 AM",
                "location": "Full day - 24 Park Street, Kolkata",
                "price": "Rs. 749 / day",
                "providerId": "nurse-2",
            },
        )
        self.assertEqual(unpublished.status_code, 422)

        payload = {
            "service": "nurses",
            "title": "Maya Patil",
            "subtitle": "GNM - Elder care",
            "date": "2026-12-30",
            "time": "08:00 AM",
            "location": "Full day - 24 Park Street, Kolkata",
            "price": "Rs. 749 / day",
            "providerId": "nurse-2",
        }
        booked = self.client.post("/appointments", headers=patient, json=payload)
        self.assertEqual(booked.status_code, 201, booked.text)
        self.assertEqual(booked.json()["providerId"], "nurse-2")
        appointment_id = booked.json()["id"]

        duplicate = self.client.post("/appointments", headers=patient, json=payload)
        self.assertEqual(duplicate.status_code, 409)

        bad_provider = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "providerId": "missing-nurse"},
        )
        self.assertEqual(bad_provider.status_code, 404)

        self.assertEqual(
            self.client.get(
                "/provider/nurse/appointments", headers=patient
            ).status_code,
            403,
        )
        nurse_list = self.client.get(
            "/provider/nurse/appointments", headers=nurse_headers
        )
        self.assertEqual(nurse_list.status_code, 200)
        self.assertEqual(len(nurse_list.json()), 1)
        item = nurse_list.json()[0]
        self.assertEqual(item["id"], appointment_id)
        self.assertEqual(item["patientName"], "Patient Nurse")
        self.assertEqual(item["patientPhone"], "+91 9876543210")
        self.assertEqual(item["status"], "upcoming")

        invalid_status = self.client.patch(
            f"/provider/nurse/appointments/{appointment_id}/status",
            headers=nurse_headers,
            json={"status": "upcoming"},
        )
        self.assertEqual(invalid_status.status_code, 422)

        completed = self.client.patch(
            f"/provider/nurse/appointments/{appointment_id}/status",
            headers=nurse_headers,
            json={"status": "completed"},
        )
        self.assertEqual(completed.status_code, 200, completed.text)
        self.assertEqual(completed.json()["status"], "completed")
        patient_list = self.client.get("/appointments", headers=patient).json()
        self.assertEqual(patient_list[0]["status"], "completed")

        again = self.client.patch(
            f"/provider/nurse/appointments/{appointment_id}/status",
            headers=nurse_headers,
            json={"status": "cancelled"},
        )
        self.assertEqual(again.status_code, 409)

        second = self.client.post(
            "/appointments", headers=patient, json={**payload, "date": "2026-12-31"}
        )
        self.assertEqual(second.status_code, 201)
        second_id = second.json()["id"]
        cancelled = self.client.patch(
            f"/appointments/{second_id}/cancel", headers=patient
        )
        self.assertEqual(cancelled.status_code, 200)
        nurse_items = self.client.get(
            "/provider/nurse/appointments", headers=nurse_headers
        ).json()
        by_id = {entry["id"]: entry for entry in nurse_items}
        self.assertEqual(by_id[second_id]["status"], "cancelled")

        notifications = self.client.get(
            "/notifications", headers=nurse_headers
        ).json()
        titles = {entry["title"] for entry in notifications}
        self.assertIn("New appointment request", titles)
        self.assertIn("Appointment cancelled", titles)

        paused = self.client.put(
            "/provider/nurse/profile",
            headers=nurse_headers,
            json={**nurse_profile, "acceptingPatients": False},
        )
        self.assertEqual(paused.status_code, 200)
        blocked = self.client.post(
            "/appointments",
            headers=patient,
            json={**payload, "date": "2027-01-02"},
        )
        self.assertEqual(blocked.status_code, 409)

    def test_suspend_account(self) -> None:
        uid = "patient-3"
        patient = headers(uid)
        self.assertEqual(self.client.get("/account/me", headers=patient).status_code, 200)
        admin = headers("admin-3", "admin")
        suspended = self.client.post(
            f"/admin/users/{uid}/suspend",
            headers=admin,
            json={"reason": "Fraudulent activity reported."},
        )
        self.assertEqual(suspended.status_code, 200)
        blocked = self.client.get("/account/me", headers=patient)
        self.assertEqual(blocked.status_code, 403)
        self_in_suspend = self.client.post(
            "/admin/users/admin-3/suspend",
            headers=admin,
            json={"reason": "Testing self suspension."},
        )
        self.assertEqual(self_in_suspend.status_code, 400)


if __name__ == "__main__":
    unittest.main()
