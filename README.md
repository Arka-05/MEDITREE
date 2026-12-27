# MEDI-TREE

**A full-stack healthcare companion app for discovering nearby care, booking services, managing appointments and reports, and accessing a 24×7 AI emergency assistant** — built with Flutter, FastAPI, Firebase, and Google Gemini.

---

## 1. Overview

MEDI-TREE (MediCare) is a cross-platform Flutter and FastAPI application focused on everyday healthcare access and emergency support. It provides:

- Browsing healthcare services and care categories
- Finding nearby facilities on a map (OpenStreetMap)
- Requesting ambulance-related services
- Booking appointments and placing pharmacy orders
- Viewing reports, notifications, and profile details
- 24×7 Emergency AI First-Aid Assistant powered by Google Gemini
- Authentication flows (login, sign up, forgot password) via Firebase Auth

> **Project status:** Both the Flutter frontend and the FastAPI backend (Firebase Auth, Cloud Firestore, and Gemini AI) are implemented and deployed live on Render.
>
> **Live API Docs (Swagger):** `https://meditree-lceo.onrender.com/docs`

---

## 2. Repository Structure

```text
MEDITREE/
├── backend/                  # FastAPI backend & AI service
│   ├── main.py               # REST API endpoints, Firebase & Gemini integration
│   ├── requirements.txt      # Python dependencies
│   └── .gitignore
├── docs/                     # Project documentation
│   └── MAPS_SETUP.md         # Map/location configuration notes
├── frontend/                 # Flutter application (Android, iOS, Web)
│   ├── android/              # Android platform project
│   ├── ios/                  # iOS platform project
│   ├── web/                  # Web platform assets
│   ├── assets/               # Images and static assets
│   ├── lib/                  # Dart application source
│   │   ├── core/             # App state, theme, models, data
│   │   ├── screens/          # Feature screens and flows
│   │   ├── services/         # Backend API & external integrations (OSM)
│   │   ├── utils/            # Utilities (map environment/config)
│   │   └── widgets/          # Reusable UI components
│   ├── test/                 # Flutter widget/unit tests
│   ├── pubspec.yaml          # Flutter dependencies and assets
│   ├── pubspec.lock          # Locked dependency versions
│   └── analysis_options.yaml # Dart/Flutter lint configuration
├── .gitignore
├── LICENSE
└── README.md
```

---

## 3. Tech Stack

**Frontend**
- **Framework:** Flutter (Dart)
- **Platforms:** Android, iOS, Web
- **Maps/Location:** `flutter_map`, `latlong2`, `geolocator` (OpenStreetMap-based)
- **Auth & Networking:** `firebase_auth`, `http`, `url_launcher`
- **Linting:** `flutter_lints`

**Backend & Cloud**
- **Framework:** FastAPI (Python), Uvicorn
- **Auth & Database:** Firebase Admin SDK (Firebase Authentication + Cloud Firestore)
- **AI Assistant:** Google Gemini API (`google-genai`)
- **Hosting:** Render (auto-deployed from `main`)

---

## 4. API Endpoints

All endpoints require a Firebase ID token (`Authorization: Bearer <token>`):

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` / `PUT` | `/profile` | Fetch or update user medical profile |
| `POST` / `GET` / `PATCH` | `/appointments` | Book, list, or cancel appointments |
| `POST` / `GET` / `PATCH` | `/ambulance-requests` | Request, list, or cancel ambulance bookings |
| `POST` / `GET` / `PATCH` | `/medicine-orders` | Place, list, or cancel pharmacy orders |
| `GET` | `/reports` | Fetch user medical reports |
| `GET` / `PATCH` | `/notifications` | Fetch notifications or mark as read |
| `POST` | `/chat` | 24×7 Emergency AI First-Aid Assistant |

---

## 5. Prerequisites

Install the following before running the project:

- **Flutter SDK** (compatible with Dart SDK `^3.13.3` as defined in `frontend/pubspec.yaml`)
  - Verify: `flutter --version`
- **Dart SDK** (bundled with Flutter)
  - Verify: `dart --version`
- **Python 3.10+** (for running the FastAPI backend locally)
  - Verify: `python --version`
- **Platform toolchain** (as needed): Android Studio / Android SDK, Xcode (macOS, for iOS), Chrome (for web)
  - Verify setup: `flutter doctor`

---

## 6. Run Locally

### Clone the repository

```bash
git clone [https://github.com/aritramondal436-blip/MEDITREE.git](https://github.com/aritramondal436-blip/MEDITREE.git)
cd MEDITREE
```

### Run the Frontend (Flutter)

```bash
cd frontend
flutter pub get
flutter run
```

**Run on Web (Chrome):**

```bash
cd frontend
flutter run -d chrome
```

### Run the Backend (FastAPI)

```bash
cd backend
pip install -r requirements.txt
uvicorn main:app --reload
```

> **Note:** Set `GOOGLE_APPLICATION_CREDENTIALS` and `GEMINI_API_KEY` as environment variables for full functionality, or set `DEMO_MODE=1` to run with in-memory storage without Firebase.

---

## 7. Configuration

- Map/location behavior uses OpenStreetMap services. See [`docs/MAPS_SETUP.md`](docs/MAPS_SETUP.md) for map-related setup and notes.
- Platform-specific configuration lives under `frontend/android/`, `frontend/ios/`, and `frontend/web/`.
- Backend secrets (`GEMINI_API_KEY`, `GOOGLE_APPLICATION_CREDENTIALS`) are managed via Render Environment Variables and are never committed to Git.

---

## 8. Development & Verification

Run these from the `frontend/` directory:

```bash
# Static analysis
flutter analyze

# Run tests
flutter test

# Format code
dart format .
```

---

## 9. Documentation

- [docs/MAPS_SETUP.md](docs/MAPS_SETUP.md) — map and location setup notes

---

## 10. License

This project is licensed under the MIT License. See [LICENSE](LICENSE) for details.
