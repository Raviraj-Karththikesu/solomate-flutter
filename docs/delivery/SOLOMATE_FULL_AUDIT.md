# SoloMate full audit: backend, Flutter and Angular together

Run on 2026-12-02 against the local backend (https://localhost:7120, isolated LocalDB) with all open branches combined.

## Results
| Area | How | Result |
|---|---|---|
| Backend, every Swagger operation | `tests/SoloMate.LiveCheck` on the combined build (4 isolated hosts) | **430/430 checks, 147 operations called live, inventory complete** |
| Angular | `ng test`, `ng build` | 865 tests pass, production build clean |
| Flutter | `flutter analyze`, `flutter test` | clean, 270 tests pass |
| Registration, OTP email, verify, login, forgot-password | API against the local mail catcher | pass (needs Mailpit running) |
| HelpMe lifecycle | `docs/helpme/scripts/helpme-e2e.mjs` | 37/37 |
| HelpMe failure paths | `helpme-failures.mjs` | 20/21 (the 1 is the open withdrawal decision, below) |
| Connect Me incl. SignalR | `docs/connect-me/scripts/e2e.mjs` | 31/31 |
| Provider submit, admin approve, listing publish, traveler sees it | `solomate-angular/docs/portals/scripts/provider-publishing-flow.mjs` + browser | pass |
| Flutter in the browser (phone width) | Home, Explore, Local Lens, Trip Planning, Connect Me, Help Me, Profile, Notifications, login, wrong password, forgot password, logout | all load with real data |
| Angular in the browser | separate admin and provider sign-in, provider dashboard, business profile, listings, admin providers, categories, Listing Review | pass |

## Fixed in this pass
* **Sign-out** sent travelers back through the onboarding carousel; it now returns to sign-in.
* **Garbled text** ("â€") in the onboarding copy (a dash saved through the wrong encoding); fixed, and `test/source_encoding_test.dart` guards `lib/` against it.
* **API check coverage**: LiveCheck and the API inventory now include change-password, admin listing review and Local Lens (backend PRs #34, #35).

## Things to know before demos
* Registration and password reset need email. Start Mailpit (`mailpit --listen 127.0.0.1:8025 --smtp 127.0.0.1:1025 --smtp-auth-allow-insecure`) before the backend, or the API returns 503.
* After a full page reload the Flutter web app and the Angular portals sign out (tokens live in memory by design).
* A browser may keep an old Flutter web build cached; hard reload after a rebuild.
* Re-requesting a connection right after disconnecting returns a generic validation error. The app shows a generic failure; a clearer message needs a backend error code.

## Open decisions and gaps (not fixed, by design or by missing approval)
* HelpMe: a helper withdrawing cancels the request. The lead chose "return to searching", but that needs a schema change (backend PR #33, marked not ready).
* HelpMe: helper-to-requester Google navigation and live tracking need the precise-location proposal approved.
* HelpMe notifications for decline, on-the-way, arrived and withdrawal are not produced by the backend.
* Provider media and document upload are policy-gated (503).
* Push notifications (FCM) are not configured, so none were tested. Android emulator and iOS were not run.
* Emergency directory returns 503 until verified data is approved (the app says so).
* `SoloMate.Administration.Tests` fails its schema-inventory check on `develop` as well (pre-existing).
* Merging backend PRs #34 and #35 will conflict in `BACKEND_API_INVENTORY.csv` (both append rows); keep both sets.
