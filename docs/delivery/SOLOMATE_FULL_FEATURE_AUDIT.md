# SoloMate Full Feature Audit

Date: 2026-12-01. Scope: backend (`develop` 65a3d86 + PR #31), Flutter (PRs #4, #6, #7 and the
Google Maps branch), Angular (`develop` 892cccf).

Status vocabulary: **Source** = implemented in code, **Unit** = automated tests pass, **API** = called against
the running backend, **DB** = persisted result checked, **UI** = seen working in a browser,
**E2E** = full journey verified, **Blocked** = external dependency.

Nothing below is marked E2E unless a person-visible journey was actually run end to end.

## Backend

| Module | Source | Unit | API | DB | Notes |
|---|---|---|---|---|---|
| Authentication (register, login, OTP, forgot/reset, refresh, logout) | yes | yes (61 + 38) | yes | yes | Email via Gmail SMTP configured locally; Resend limited to account owner without a verified domain |
| Change password (`POST /api/auth/change-password`) | yes | yes | yes | yes | PR #31; other sessions revoked, current kept |
| Trip Planning | yes | yes (32 + 28 + 5) | yes: estimate, save, list, detail, start, complete | yes | Verified with a live Google Routes key, including the full wizard journey in the browser |
| Home / Profile / Settings | yes | partial | yes | yes | Preferences and profile verified through the app |
| Connect Me | yes | runtime tests need SQL | yes | yes | Requests send/cancel verified through the app and API |
| HelpMe | yes | SQL tests need SQL | yes | yes | Helping mode toggle verified; full assignment journey not rerun this pass |
| Notifications | yes | SQL tests need SQL | inbox/unread count | yes | FCM delivery: **Blocked** (no credentials) |
| System Administration | yes | `Administration.Tests` could not create its isolated database here | not rerun | not rerun | See the test report |
| Service Provider | yes | yes (49 asset checks) | not rerun | not rerun | |
| Health and Swagger | yes | yes (19) | yes | n/a | |
| Google Maps adapters | yes | yes (34, scripted handler) | yes (Routes via backend, Places direct) | n/a | Backend Places adapter not enabled locally |

## Flutter

| Area | Source | Unit | UI (browser) | Notes |
|---|---|---|---|---|
| Authentication | yes | yes | login verified | |
| Home | yes | yes | yes, desktop and 390 px | Heart saves persist |
| Explore / destination | yes | partial | yes | Destination page shows a map |
| Profile and settings | yes | partial | yes | Theme, Helping Mode, Notifications, Change Password |
| Trip Planning | yes | partial | full wizard (5 steps), save, list, trip detail, Map View, start, finish | Wizard edit flow, reorder by drag and trip cancel not driven |
| Connect Me | yes | partial | yes | Send-request journey verified end to end against the backend |
| HelpMe | yes | partial | active-request view | Searching and cancel screens not exercised live |
| Notifications | yes | yes | bell and unread dot | Push: **Blocked** |
| Maps | Google SDK wired, OSM fallback | fallback only | Google map renders on web | Android / iOS not verified |

## Angular

| Area | Source | Unit | Build | Notes |
|---|---|---|---|---|
| Admin portal | yes | 844 tests across 62 files pass | production build OK | Real-API admin journeys not rerun this pass |
| Service Provider portal | yes | included above | included above | |
| Auth integration and session refresh | yes | yes | yes | |
