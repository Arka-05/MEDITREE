# Maps and Location Setup (MediTree)

This document reflects the **current implementation** in the Flutter app. Some older notes claimed `flutter_map`, OpenStreetMap tiles, 4 km caching or sample markers; those are not present in the current outer app.

## Current behavior

- **Nearby hospitals:** `frontend/lib/services/hospital_locator_service.dart` queries the public Overpass API (`https://overpass-api.de/api/interpreter`) for `amenity=hospital` within **5000 m** of the user's position (configurable via `HospitalLocatorService.radiusMeters`). Results are sorted by distance and shown in `NearbyHospitalsScreen`.
- **Location:** `geolocator` requests location permission and the current GPS position. No background location is used.
- **Directions/maps links:** `url_launcher` opens a `geo:` intent on mobile (falling back to Google Maps directions) or `https://www.google.com/maps/...` links on web/desktop. Nearby care category tiles also open Google Maps search links. This does **not** require a Google Maps SDK API key.
- **No embedded map view:** there is currently no `flutter_map` or `google_maps_flutter` widget in the app, no tile caching layer, and no sample markers. Failures show explicit error states instead of fake hospital data.

## Data sources and limits

- Overpass API: `https://overpass-api.de/api/interpreter`
- OpenStreetMap attribution: [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) (required when displaying OSM-derived data)
- The public Overpass instance has usage limits. For production traffic, use a dedicated or self-hosted Overpass endpoint and respect its usage policy.

## Platform permissions

- **Android:** `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, and `INTERNET` are declared in `frontend/android/app/src/main/AndroidManifest.xml`.
- **iOS:** `NSLocationWhenInUseUsageDescription` is declared in `frontend/ios/Runner/Info.plist`.
- No Google Maps API key or `MAPS_API_KEY` metadata is needed for the current external-link behavior.

## Roadmap: Phase 9 live ambulance tracking

Real in-app live tracking (Phase 9) is **not implemented yet** and requires a decision:

1. **Google Maps SDK:** add `google_maps_flutter`, enable billing, create restricted Android/iOS API keys, and configure platform keys outside source control; or
2. **OpenStreetMap stack:** add `flutter_map` with a production-suitable tile provider/self-hosting and keep OSM attribution.

Either option also requires backend/Firestore support for ambulance locations, request status updates, and privacy/retention controls. Until then, the app only opens external map links and does not claim live GPS tracking.
