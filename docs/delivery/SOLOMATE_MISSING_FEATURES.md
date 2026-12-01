# SoloMate Missing Features and Blockers

Date: 2026-12-01.

## Blocked by an external dependency

| Item | Why | What unblocks it |
|---|---|---|
| Live Google Routes | **Resolved 2026-12-01**: key supplied, route estimate and trip save verified (see the Google Maps report) | n/a |
| Google Maps on Android / iOS | Web verified. Native needs per-platform keys (Maps SDK for Android / iOS) and a device or emulator | Platform-restricted keys and a device |
| Push notifications | No FCM credentials | FCM project credentials |
| Public email delivery | Resend needs a verified sender domain; the Gmail SMTP path is a local-testing route only | A verified domain |

## Not implemented (needs a decision or contract)

| Item | Detail |
|---|---|
| Route totals on saved trips | The backend stores no distance or duration with a saved trip; the app shows none until a route is calculated |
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
