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
