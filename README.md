# MEDI-TREE

**A full-stack healthcare marketplace and companion app** built with Flutter, FastAPI, Firebase (Auth, Cloud Firestore, Storage) and Google Gemini.

MediTree lets patients find care, book services, manage appointments and reports, and reach a 24×7 emergency first-aid assistant. Providers (doctors, hospitals, pharmacies, nurses, ambulance operators and diagnostic centres) can register through a common onboarding flow and become visible only after administrator verification.

---

## 1. Overview

- Patient home, service catalog (doctors, hospitals, pharmacy, nurses, medical tests & diagnostics, ambulance), appointments, reports, notifications and profile
- Nearby hospital search using OpenStreetMap's Overpass API, device location via `geolocator`, and directions opened in external maps apps
- Real Firebase Authentication, including a real Firebase password-reset email flow
- Provider registration with private document upload, pending-review status, rejection/resubmission and admin approval
- Admin verification panel (visible only to admin accounts) with status filters, private document preview, approve/reject with reason, and account suspension
- Verified doctor directory (search by name, speciality, clinic or language; speciality filters; loading/error/empty states), doctor public profiles with published slots and a doctor dashboard for profile/availability management and appointment status updates
- Doctor-linked appointment booking validated against the doctor's approved status, accepting-patients flag and published availability slots
- Verified hospital directory (search by name, location, speciality or facility; hospital-type filters; loading/error/empty states), public hospital profiles with bed counts, facilities, emergency availability and published slots, and a hospital dashboard for profile/bed/slot management and patient appointment status updates
- Hospital-linked appointment requests validated against the hospital's approved status, accepting-patients flag and published availability slots
- Verified pharmacy directory (search by name, area, description or opening hours; loading/error/empty states), pharmacy details with live inventory and stock status, prescription-aware ordering with uploaded/AI-checked prescriptions, and a pharmacy dashboard for profile, delivery details, inventory and order fulfilment management
- Pharmacy orders validated against approved/non-suspended pharmacies, accepting-orders status, listed medicine inventory, live stock and prescription proof for prescription-only medicines
- Role-based backend enforcement (`patient`, `doctor`, `hospital`, `pharmacy`, `nurse`, `ambulance_provider`, `diagnostic_centre`, `admin`)
- 24×7 Emergency AI First-Aid Assistant and prescription image analysis powered by Google Gemini

> **Project status:** This repository contains the patient app plus the secure marketplace foundation (provider onboarding, admin verification, the verified doctors, hospitals and pharmacies modules, Firestore/Storage rules and role scripts). The Flutter app's default `API_BASE_URL` points to `https://meditree-lceo.onrender.com`; redeploy the backend to that service for the new endpoints to be reachable from a release build, or pass `--dart-define=API_BASE_URL=...` for a local/other backend.
>
> **Live API Docs (Swagger):** `https://meditree-lceo.onrender.com/docs`

---

## 2. Repository Structure

```text
MEDITREE/
├── backend/
│   ├── main.py                  # Thin FastAPI entrypoint (CORS + routers)
│   ├── app/
│   │   ├── config.py            # Environment-driven settings
│   │   ├── auth.py              # Bearer token auth, role dependencies
│   │   ├── roles.py             # Roles and provider collections
│   │   ├── store.py             # Firestore/in-memory store abstraction
│   │   ├── storage_service.py   # Private Firebase Storage wrapper
│   │   ├── uploads.py           # MIME/size upload validation
│   │   ├── schemas.py           # Pydantic validation models
│   │   └── routers/
│   │       ├── legacy.py        # Patient profile, bookings, chat, AI
│   │       ├── providers.py     # Provider onboarding and status
│   │       ├── admin.py         # Verification, document review, suspension
│   │       ├── doctors.py       # Verified doctor directory, profile and appointments
│   │       ├── hospitals.py     # Verified hospital directory, profile and appointments
│   │       └── pharmacy.py      # Verified pharmacy directory, inventory and orders
│   ├── scripts/
│   │   ├── assign_role.py       # Assign roles / provision providers
│   │   └── bootstrap_admin.py   # Create the first admin account
│   ├── tests/                   # Backend API tests (DEMO_MODE)
│   ├── .env.example             # Environment variable template
│   └── requirements.txt
├── docs/
│   └── MAPS_SETUP.md            # Current map/location behavior and Phase 9 plan
├── frontend/
│   ├── android/ ios/ web/       # Platform projects
│   ├── lib/
│   │   ├── core/                # App state, theme, models, provider/doctor/hospital/pharmacy models
│   │   ├── screens/             # Patient screens, provider onboarding, admin verification, doctors, hospitals, pharmacy
│   │   ├── services/            # API client, provider/admin/doctor/hospital/pharmacy services, hospital locator
│   │   └── widgets/             # Reusable UI components
│   ├── test/                    # Flutter widget/unit tests
│   ├── firestore.rules          # Client read-only rules (backend writes only)
│   ├── storage.rules            # Private document/prescription rules
│   ├── firebase.json            # FlutterFire + rules deployment config
│   ├── .firebaserc              # Firebase project alias
│   └── pubspec.yaml
├── .gitignore
├── LICENSE
└── README.md
```

---

## 3. Tech Stack

**Frontend**
- Flutter (Dart `^3.13.3`)
- `firebase_core`, `firebase_auth` (email/password, password reset)
- `http` REST client to the FastAPI backend
- `geolocator`, `latlong2`, `url_launcher` for nearby hospital search and external directions
- `image_picker` for profile/prescription/provider document photos

**Backend & Cloud**
- FastAPI + Uvicorn, Pydantic validation
- Firebase Admin SDK: Firebase Auth, Cloud Firestore, Firebase Storage
- Google Gemini API (`google-genai`)
- `python-multipart` for validated multipart uploads

---

## 4. Security Model

- **Authentication:** the backend verifies Firebase ID tokens (`Authorization: Bearer <token>`). `DEMO_MODE=1` is for local tests only, using `X-Demo-User` / `X-Demo-Role` headers with in-memory storage.
- **Authorization:** roles live authoritatively in `users/{uid}.role`; provider roles are mirrored to Firebase custom claims when an admin approves an application. New accounts default to `patient`.
- **Provider verification:** registration creates a `provider_applications/{uid}` document with `pending` status and private documents under `provider_documents/{uid}/`. Only admins can list applications, download documents, approve or reject. Approval creates the role collection profile (e.g. `doctors/{uid}`) and updates the user role/claims. The in-app admin panel checks the server-side account role; non-admin users see an access-denied state, and every admin API enforces the admin role again on the backend.
- **Uploads:** the backend validates file size, MIME magic bytes and extension before storing in Firebase Storage. Prescriptions and provider documents are never publicly writable from the client.
- **Firestore/Storage rules:** all client writes are denied; users can read only their own account data, and approved provider profiles are publicly readable. The FastAPI backend writes through the Admin SDK.
- **CORS:** only origins listed in `ALLOWED_ORIGINS` are allowed; when unset, only localhost/127.0.0.1 development origins are permitted.
- **Secrets:** service-account JSON files, `.env` files and private keys must stay outside the repository (see `.gitignore` and `backend/.env.example`).

---

## 5. API Endpoints

All endpoints except `/health` require authentication. In production this is a Firebase ID token; in local `DEMO_MODE=1` tests use demo headers.

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/health` | Service health and demo-mode flag |
| `GET` / `PUT` | `/profile` | Fetch or update patient profile |
| `POST` / `GET` | `/appointments` | Book or list appointments |
| `PATCH` | `/appointments/{id}/cancel` | Cancel an appointment |
| `POST` / `GET` | `/ambulance-requests` | Request or list ambulance requests |
| `PATCH` | `/ambulance-requests/{id}/cancel` | Cancel an ambulance request |
| `POST` / `GET` | `/medicine-orders` | Place or list medicine orders |
| `PATCH` | `/medicine-orders/{id}/cancel` | Cancel a medicine order |
| `GET` | `/reports` | Fetch medical reports |
| `GET` | `/notifications` | Fetch notifications |
| `PATCH` | `/notifications/{id}/read` | Mark a notification as read |
| `POST` | `/chat` | Emergency first-aid assistant |
| `POST` | `/analyze-prescription` | Validate/store a prescription image and analyze it with Gemini |
| `GET` | `/account/me` | Current account role and provider status |
| `GET` | `/provider/applications/me` | Current account plus provider application |
| `POST` | `/provider/applications` | Submit/resubmit a provider application (multipart with 1–5 documents) |
| `GET` | `/admin/provider-applications` | Admin: list applications (optional `?status=`) |
| `GET` | `/admin/provider-applications/{uid}/documents/{doc_id}` | Admin: download a private document |
| `POST` | `/admin/provider-applications/{uid}/approve` | Admin: approve and grant provider role |
| `POST` | `/admin/provider-applications/{uid}/reject` | Admin: reject with a reason |
| `POST` | `/admin/users/{uid}/suspend` | Admin: suspend a user and revoke tokens |
| `GET` | `/doctors` | List verified, non-suspended doctors (optional `?q=` and `?specialization=`) |
| `GET` | `/doctors/{uid}` | Public verified doctor profile |
| `GET` / `PUT` | `/provider/doctor/profile` | Approved doctor: fetch or update public profile, fee and available slots |
| `GET` | `/provider/doctor/appointments` | Approved doctor: list patient appointments (optional `?status=`) |
| `PATCH` | `/provider/doctor/appointments/{id}/status` | Approved doctor: mark an upcoming appointment `completed` or `cancelled` |
| `GET` | `/hospitals` | List verified, non-suspended hospitals (optional `?q=` and `?hospitalType=`) |
| `GET` | `/hospitals/{uid}` | Public verified hospital profile |
| `GET` / `PUT` | `/provider/hospital/profile` | Approved hospital: fetch or update public profile, beds, facilities and slots |
| `GET` | `/provider/hospital/appointments` | Approved hospital: list patient appointment requests (optional `?status=`) |
| `PATCH` | `/provider/hospital/appointments/{id}/status` | Approved hospital: mark an upcoming request `completed` or `cancelled` |
| `GET` | `/pharmacies` | List verified, non-suspended pharmacies (optional `?q=`) |
| `GET` | `/pharmacies/{uid}` | Public verified pharmacy profile with listed medicines |
| `GET` / `PUT` | `/provider/pharmacy/profile` | Approved pharmacy: fetch or update public profile, delivery and accepting-orders settings |
| `GET` / `POST` | `/provider/pharmacy/medicines` | Approved pharmacy: list or add medicines |
| `PUT` / `DELETE` | `/provider/pharmacy/medicines/{id}` | Approved pharmacy: update or remove a medicine |
| `GET` | `/provider/pharmacy/orders` | Approved pharmacy: list patient medicine orders (optional `?status=`) |
| `PATCH` | `/provider/pharmacy/orders/{id}/status` | Approved pharmacy: advance order status (`confirmed`, `packed`, `outForDelivery`, `delivered`) or `cancelled` |

Doctor and hospital booking rules: submitting `POST /appointments` with `providerId` requires the provider to be approved and not suspended, accepting requests, the chosen time to be one of the provider's published `availableSlots`, and the same provider/date/time not to already have an upcoming appointment.

Pharmacy order rules: submitting `POST /medicine-orders` requires a `providerId` for an approved, non-suspended pharmacy that is accepting orders, plus a `medicineId` in that pharmacy's inventory with enough stock. Prescription-only medicines require a verified prescription upload path owned by the patient. The backend uses the pharmacy's stored name/price and never trusts client-supplied medicine names or prices; stock is decremented on order placement and restored if the order is cancelled. No online payment is collected in the app.

Provider roles: `doctor`, `hospital`, `pharmacy`, `nurse`, `ambulance_provider`, `diagnostic_centre`. The Flutter admin verification panel uses these admin endpoints; later roadmap phases will add provider-specific modules on top of the shared base.

---

## 6. Prerequisites

- **Flutter SDK** compatible with Dart `^3.13.3` (`flutter --version`)
- **Python 3.10+** (`python --version`)
- **Platform toolchain** as needed: Android Studio / Android SDK, Xcode (macOS/iOS), Chrome (web)
- For real Firebase/Storage integration: a Firebase service-account JSON file kept **outside** the repository and the Firebase CLI (`npm install -g firebase-tools`) for deploying rules.

Check Flutter setup with `flutter doctor`.

---

## 7. Run Locally

### Frontend (Flutter)

```bash
cd frontend
flutter pub get
flutter run
```

Point the app at a local backend:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

(Use `http://localhost:8000` for web/desktop/iOS simulator; `10.0.2.2` is the Android emulator host loopback.)

### Backend (FastAPI)

```bash
cd backend
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
# Fill in real values in .env (never commit it), or set DEMO_MODE=1 for local testing.
uvicorn main:app --reload --env-file .env
```

- **Demo/testing mode:** `DEMO_MODE=1` uses in-memory storage and does not contact Firebase. This is only for local development/tests; requests identify the user via `X-Demo-User` / `X-Demo-Role`.
- **Production mode:** set `GOOGLE_APPLICATION_CREDENTIALS` to a service-account file outside the repo, plus `FIREBASE_STORAGE_BUCKET`, `GEMINI_API_KEY` and `ALLOWED_ORIGINS` as needed.

### Firebase rules and admin bootstrap

Rules files are provided but **not yet deployed** from this workspace (no Firebase CLI/service-account credentials were available). Once credentials are configured:

```bash
cd frontend
firebase login
firebase deploy --only firestore:rules,storage --project meditree-7de84
```

Create the first administrator (requires real Admin credentials; refuses `DEMO_MODE=1`):

```bash
cd backend
export GOOGLE_APPLICATION_CREDENTIALS=/secure/path/service-account.json
source .venv/bin/activate
python scripts/bootstrap_admin.py --email admin@example.com
# Or assign any role:
python scripts/assign_role.py --email doctor@example.com --role doctor --name "Dr Example"
```

Users sign up normally in the app and default to the `patient` role. After sign-in, **Profile → Register as a provider** (or the drawer item) submits the onboarding form and documents for admin review.

Approved doctors can open **Profile → Doctor dashboard** (or **drawer → Doctor Dashboard**) to publish their speciality, clinic details, consultation fee, available appointment slots and accepting-patients toggle, and to mark patient appointments completed or cancelled. Patients browse **Home → Doctors** or **drawer → Find Doctors**; the old hardcoded doctor catalog is no longer used.

Approved hospitals can open **Profile → Hospital dashboard** (or **drawer → Hospital Dashboard**) to publish hospital type, contact details, address, facilities, specialities, bed counts, emergency availability, OPD fee, appointment slots and accepting-requests toggle, and to complete or cancel patient requests. Patients browse **Home → Hospitals** to see the verified hospital directory; the old hardcoded hospital catalog is no longer used. The separate **Nearby Care** map on the home screen still uses OpenStreetMap/Overpass for external map search.

Approved pharmacies can open **Profile → Pharmacy dashboard** (or **drawer → Pharmacy Dashboard**) to publish contact, address, delivery radius, opening hours and accepting-orders settings, manage medicine inventory (price, stock, unit, prescription requirement) and update order fulfilment status. Patients browse **Home → Pharmacy** or the quick-booking Pharmacy option to see verified pharmacies, inspect in-stock medicines and place orders; the old hardcoded pharmacy catalog is no longer used. **Home → My medicine orders** shows the patient's orders and status timeline.

Admin accounts see **Profile → Admin verification** and **drawer → Admin Verification**. The panel lists applications by status (Pending, Approved, Rejected, Suspended, All), opens application details and private documents, supports image document preview (PDF files are fetched securely but require an external viewer), approves or rejects with a validated reason, and can suspend accounts. If an existing account is promoted via `bootstrap_admin.py`/`assign_role.py` while signed in, reload the app or sign out/in so the client fetches the new role.

### Forgot password

`ForgotPasswordScreen` calls `FirebaseAuth.instance.sendPasswordResetEmail`. Firebase sends the reset email; no client secret is used.

---

## 8. Development & Verification

Backend:

```bash
cd backend
.venv/bin/python -m unittest discover -s tests -v
```

Frontend:

```bash
cd frontend
flutter analyze
flutter test
dart format .
```

---

## 9. Roadmap Status

- **Phase 1:** baseline inspection and existing test/analyze baseline recorded
- **Phase 2:** secure foundation, roles/auth, provider registration, real forgot-password, rules files, docs
- **Phase 3:** admin verification panel (application review, document preview, approve/reject, suspension) — implemented against the backend admin APIs
- **Phase 4:** verified doctors module — backend doctor directory/profile/appointments APIs, doctor booking validation, Flutter verified-doctor directory, doctor profile/appointment dashboard and tests — implemented against the backend APIs
- **Phase 5:** verified hospitals module — backend hospital directory/profile/appointments APIs, hospital booking validation, Flutter verified-hospital directory, hospital dashboard and tests — implemented against the backend APIs
- **Phase 6:** verified pharmacy module — backend pharmacy directory/profile/inventory/order APIs, pharmacy order validation, Flutter verified-pharmacy directory, prescription-aware order flow, pharmacy dashboard and tests — implemented against the backend APIs
- **Phases 7–10:** provider-specific modules (nurses, diagnostics), ambulance live tracking, payment decision and end-to-end testing — pending

## 10. Known Baseline Notes

- `flutter analyze` still reports pre-existing deprecation info and errors in `test/hospital_locator_screen_test.dart`, which constructs `NearbyHospitalsScreen` with stale named parameters.
- Some pre-existing widget tests (login/demo-text expectations, ambiguous `View All`, bottom-nav color expectations) fail against the current UI and are unrelated to the secure foundation work.
- No live payment gateway is integrated; online payments are intentionally not faked.
- Embedded live map tracking (Phase 9) is not implemented yet. Current map behavior is documented in [`docs/MAPS_SETUP.md`](docs/MAPS_SETUP.md).
- iOS lacks `GoogleService-Info.plist`; Android and web Firebase options are configured.
- Verified doctor, hospital and pharmacy APIs were exercised with backend unit tests in `DEMO_MODE=1` and Flutter widget tests with injected services; live Firebase/Storage/rules checks still require the credentials and CLI noted above. Provider appointment slot and pharmacy stock checks are enforced in the API, but Firestore writes are not wrapped in multi-document transactions yet, so concurrent bookings/orders could race under heavy load.

---

## 11. Documentation

- [docs/MAPS_SETUP.md](docs/MAPS_SETUP.md) — current location/hospital search behavior and Phase 9 map plan

---

## 12. License

This project is licensed under the MIT License. See [LICENSE](LICENSE) for details.
