# SoloMate End-to-End Test Report

Date: 2026-12-01. Every number below came from a command run during this delivery.

## Automated suites

| Suite | Command | Result |
|---|---|---|
| Flutter analyze | `flutter analyze` | no issues |
| Flutter tests | `flutter test` | 243 passed |
| Flutter web build (no key) | `flutter build web --release` | built |
| Flutter web build (key defined, Google path compiled) | `flutter build web --release --dart-define=GOOGLE_MAPS_API_KEY=...` | built (compile check only) |
| Angular unit tests | `ng test --watch=false` | 844 passed in 62 files |
| Angular production build | `ng build` | built |
| Backend build | `dotnet build` | 0 warnings, 0 errors |
| Auth controller tests | `dotnet run --project tests/SoloMate.Authentication.ControllerTests` | 38/38 |
| Google Maps adapter tests | `...GoogleMaps.AdapterTests` | 34/34 (scripted handler; **no live call**) |
| Health and Swagger | `...Health.Tests` | 19 checks, 0 failed |
| JWT component tests | `...Jwt.ComponentTests` | 61 checks |
| Trip Planning component | `...TripPlanning.ComponentTests` | 32 passed |
| Trip Planning controller | `...TripPlanning.ControllerTests` | 28/28 |
| Trip Planning home adapter | `...TripPlanning.HomeAdapterTests` | 5/5 |
| Service Provider assets | `...ServiceProvider.AssetTests` | 49 checks |
| Administration | `...Administration.Tests` | **did not run**: could not create its isolated database on this machine |

Not run in this pass: the SQL suites (HelpMe, Notifications, Connect Me runtime, Jwt SQL, Trip Planning SQL),
LiveCheck, Flutter device/emulator tests, Android/iOS builds. An earlier session recorded LiveCheck 410/410 and
HelpMe SQL 113/113 against the previous develop; they were not repeated here.

## Browser journeys against the real backend

Flutter web, desktop width and 390 px width, test traveler account:

- Sign in, Home render, heart save (persisted across sign-out), Explore, destination page with map.
- Trip Planning: the full five-step wizard against live Google Routes (name, district, dates, start/finish, places, order with map, route with Google route and map, review, save, "Trip saved"); a saved trip appears in My Trips; trip detail shows a Google map; full-screen Map View; Start trip and Finish trip, confirmed by API read-back.
- Connect Me discover, traveler profile, send request (confirmation, sent dialog, request reached the backend), cancel.
- HelpMe with an existing active request (progress view).
- Profile: create profile, stats, dark theme, Helping Mode on and off, Change Password row.

Findings fixed during these runs are in `SOLOMATE_FIX_EVIDENCE.md`.

## Open

- Theme restore at sign-in was not conclusively verified (see API report).
- Not driven: drag to reorder stops, remove a stop, edit an existing trip, cancel a trip, interest filtering in the wizard.
- Four test trips remain on the local test account (a delete of them was not permitted in this session).
- Google maps on Android and iOS.
