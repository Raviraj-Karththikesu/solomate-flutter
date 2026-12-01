# SoloMate Google Maps Verification

Status: **Verified live for Routes, Places (direct), and the Flutter web Google map. Android and iOS not verified.**

Date: 2026-12-01. One key (project owner supplied, stored in `%USERPROFILE%\.solomate\google-maps-key.txt`,
never in the repository) was used for both the backend and the Flutter web build.

## Approved map usages

| Where | Status |
|---|---|
| Trip detail map and full-screen Trip Map View | **Verified live** (Google map, markers, route line, route card) |
| Trip wizard: order step and route review | **Verified live** (order step map; route review shows the real driving route, 7.7 km, 30 min) |
| Destination page | Same widget; not re-checked with Google (was checked with the OpenStreetMap fallback) |
| HelpMe location display | Not built: no endpoint returns a helper or requester location |

## Live results

| Check | How | Result |
|---|---|---|
| Google Routes `computeRoutes` Colombo to Kandy | direct call with the key | 200, 147,960 m, 12,933 s |
| Google Places `searchText` | direct call with the key | 200, returned Sri Dalada Maligawa with coordinates |
| Backend route estimate, Kandy origin, 2 stops, 1 day | `POST /api/v1/trips/route-estimates` | 200, `source: GoogleRoutes`, `routeStatus: Available`, 13,838 m, 2,536 s, polyline present, itinerary `Complete`, warnings: durations are estimates, no live traffic, opening hours unverified |
| Backend route estimate, Colombo origin, same stops, 1-2 days | same endpoint | 422 `itineraryStatus: Conflict`. Real legs came back (116,306 m / 6,334 m / 145,146 m). The backend refuses an itinerary that does not fit the day ("Next-day routing requires an approved overnight location"). This is the contract working, not a Google failure |
| Save trip | `POST /api/v1/trips` | 201; appears in `GET /api/v1/trips`; detail returns 2 stops |
| Start and finish trip | app UI, then API read-back | Saved, InProgress, Completed; API confirms `Completed` |
| Flutter web map | browser, 390 px | Google map renders ("Google" logo, "Map data ©2026 Google"), two markers, route line; full-screen view lists Day 1 stops |

## Observations and limits

- A saved trip stores **no route totals** (`totalDistanceMeters` and duration are null in the trip detail). The app now shows
  those chips only when the server has them. Showing totals for saved trips would need either the backend to persist
  them or the app to call the estimate again (a billable Routes call per view). Product decision needed.
- Saved-trip views draw a straight outline between stops, because a saved trip has no polyline. The code asks for a dashed
  line for outlines; in the web view the line looked solid, and I did not confirm why. Treat it as an outline, not a driving route.
- Distances and durations are shown only from API responses. The attraction list distance is Haversine and the API labels it so.
- The pins on web appeared in the default red; the per-day colour requested in code was not visible. Not investigated further.
- The key was used for both server and browser. For production use separate keys, restrict the browser key by HTTP referrer,
  and restrict the server key by IP.

## Wizard journey (browser, 390 px, live Google Routes)

Name, district Kandy, dates 9 Dec (1 day), Kandy city to Kandy city, two places, order step (Google map, duration change 60 to 45 min), route step (Google route 7.7 km / 30 min, Google map with the real route, full-screen Map View), review (times 08:07 to 10:48, honest warnings that opening hours are unverified, "Saving creates your plan only. It is not a booking"), save, "Trip saved" screen.

Two bugs were found on the way and fixed (see the fix evidence): the web polyline decoder turned negative steps into about 4.29 billion (route line shot off the map), and the app could not read the create response (no confirmation after saving).

## Not verified

- Google map on Android and iOS (no device, emulator or platform keys were used).
- Places via the backend adapter (the backend only enables Routes locally; Places was exercised directly with the key).
- Quota, billing-failure and offline behaviour against the live service.
