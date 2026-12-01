# SoloMate API Integration Report

Backend: https://localhost:7120 (Development host, shared LocalDB catalogue). Flutter web built with
`SOLOMATE_API_ORIGIN=https://localhost:7120`.

Verified by calling the real backend, either from the browser app or by script. A pass here means the
HTTP request returned the expected status and the persisted result was read back.

| Flow | Endpoint | Expected | Observed |
|---|---|---|---|
| Login | `POST /api/auth/login` | 200 + tokens | pass |
| Change password | `POST /api/auth/change-password` | 400 / 401 / 204 as listed in the fix evidence | pass |
| Session revocation after change | `POST /api/auth/refresh` | other session 401, current 200 | pass |
| Districts and attractions | `GET /api/v1/districts`, `GET /api/v1/attractions` | 200 with coordinates | pass (browser and script) |
| Saved places | `PUT/DELETE /api/v1/me/saved-places/{id}` and count on Profile | persisted across sign-out | pass |
| Profile create | `POST` profile through the editor | profile appears with stats | pass |
| Preferences (theme) | `GET/PUT /api/v1/me/settings/preferences` | persisted | PUT returns 200 and reads back; sign-in restore **not conclusively verified** |
| Helping mode | `GET/PUT /api/v1/helpers/helping-mode` | toggle persisted | pass; one 409 seen once and not reproduced |
| Connect Me request | `POST /api/v1/connect-me/requests`, `.../{id}/cancel` | pending then cancelled | pass |
| Route estimate | `POST /api/v1/trips/route-estimates` | Google route with polyline | pass: 13,838 m, 2,536 s, itinerary Complete (a Colombo-origin one-day plan correctly returns 422 Conflict) |
| Save / list / detail trip | `POST/GET /api/v1/trips`, `GET /api/v1/trips/{id}` | 201, listed, 2 stops | pass |
| Start / finish trip | trip lifecycle endpoints via the app | InProgress then Completed | pass (API read-back: Completed) |
| Notifications unread count | `GET /api/v1/me/notifications?filter=unread` | bell dot | pass |

Not verified in this pass: HelpMe create/accept/arrive/complete through the UI, Admin and Provider API
journeys, SignalR chat, notification device registration and delivery, trip wizard screens driven through the UI.

## Google Maps

See `SOLOMATE_GOOGLE_MAPS_VERIFICATION.md`.
