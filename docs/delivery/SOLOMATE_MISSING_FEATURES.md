# SoloMate Missing Features and Blockers

Date: 2026-12-01.

## Blocked by an external dependency

| Item | Why | What unblocks it |
|---|---|---|
| Live Google Routes / Places | No Google Maps key is configured for the backend (`%USERPROFILE%\.solomate\google-maps-key.txt` absent). Route estimates return 503 and trips cannot be saved | A billing-enabled key with Routes API (and Places if used) enabled |
| Google Maps in Flutter (Android / iOS / web) | The SDK wiring is in place but needs a key with the Maps SDK for Android, Maps SDK for iOS and Maps JavaScript API enabled. A backend Routes key is not automatically valid for these | Platform-restricted key supplied through `GOOGLE_MAPS_API_KEY` |
| Push notifications | No FCM credentials | FCM project credentials |
| Public email delivery | Resend needs a verified sender domain; the Gmail SMTP path is a local-testing route only | A verified domain |

## Not implemented (needs a decision or contract)

| Item | Detail |
|---|---|
| Admin management of destinations and attractions | The backend exposes the catalogue read-only (`AttractionsController`: GET only). No admin create/update endpoint exists. Not added because the approved contracts do not authorise it; needs Project Lead approval |
| Flutter real-time chat | The backend has `ChatHub` at `/hubs/chat` but the Flutter app has no SignalR client and polls instead |
| Profile photo upload | No storage endpoint for traveler photos; avatars are coloured initials |
| In-app Report and Support | No support-request endpoint |
| Chat attachments | Not supported by the traveler API |
| HelpMe helper contact and live tracking | No endpoint shares helper phone or location |
| Traveler ratings | No verified rating source, so none is shown |
| Terms and Conditions text | Not published |
| App language other than English | Only English is supported |

## Environment limits on this machine

- Android and iOS builds were not run (no device or emulator was used).
- `SoloMate.Administration.Tests` could not create its isolated SQL database here.
