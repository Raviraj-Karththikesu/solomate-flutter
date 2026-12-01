# SoloMate Google Maps Verification

Status: **NOT VERIFIED LIVE. Blocked by a missing key.**

## Approved map usages found

| Where | Needs |
|---|---|
| Trip wizard: order step and route review | Map with the chosen places; driving route from the backend Routes adapter |
| Trip detail and full-screen Trip Map View | Same, from stored stops |
| Destination page | Single-place map |
| HelpMe location display | Not built: no endpoint returns a helper or requester location |

## What is implemented

- Backend: the existing Google Routes and Places adapters (`Services/TripPlanning/GoogleMaps`), enabled only
  by configuration. 34 adapter tests pass against a scripted handler.
- Flutter: `TripMap` renders a **Google map** (google_maps_flutter) when `GOOGLE_MAPS_API_KEY` is supplied at build
  time, with numbered, day-coloured markers and a route polyline. A dashed line means a straight outline, never a
  driving route.
- Web loads the Maps JavaScript API from the same build-time key (`core/config/google_maps_loader_web.dart`).
- Android reads the Gradle property `GOOGLE_MAPS_API_KEY` into the manifest; iOS reads the `GOOGLE_MAPS_API_KEY`
  build setting through `Info.plist` (`GMSApiKey`). No key is stored in the repository.
- **Without a key** the app shows an OpenStreetMap view whose attribution says "Google Maps key not configured". It is a
  real map, not Google Maps, and it is labelled as such.

## Not verified

- A Google map rendering on web, Android or iOS.
- A real Routes response (distance and duration) for a trip.
- Any Places call.
- Quota, error and unavailable-service behaviour against the live service.

Compile checks only: the web release build compiles with and without a key.

## What is needed

1. A billing-enabled key for the backend with the Routes API (and Places API if used) enabled, placed in
   `%USERPROFILE%\.solomate\google-maps-key.txt` for local runs.
2. A client key with Maps JavaScript API, Maps SDK for Android and Maps SDK for iOS enabled, restricted per platform.
   A backend key is not automatically valid for these.
3. Then re-run the trip journey and record the result here.

Distances and durations must only be shown from the API response and labelled accordingly. Haversine
distance in the attraction list is labelled as such by the backend (`distanceMethod: Haversine`).
