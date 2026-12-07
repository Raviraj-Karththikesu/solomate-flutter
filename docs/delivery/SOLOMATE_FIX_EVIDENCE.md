# SoloMate Fix Evidence

Each row is a fix made in this delivery, with how it was checked.

| Repo | Fix | File(s) | Check | Result |
|---|---|---|---|---|
| backend | Signed-in change password; wrong current password returns 400 (a 401 would sign the traveler out) | `Services/Authentication/AuthService.ChangePassword.cs`, `Controllers/Authentication/AuthController.cs`, DTO | Real host: wrong/same/mismatch/short -> 400, no token -> 401, change -> 204, old login 401, new login 200, other session refresh 401, current session refresh 200 | pass |
| backend | Route and Swagger counts for the new route | `tests/SoloMate.Authentication.ControllerTests/Program.cs` | controller suite | 38/38 |
| flutter | Home, Explore, destination, saved places store, Profile | `lib/features/home/**`, `lib/features/profile_settings/**` | analyze, tests, browser | pass |
| flutter | Change Password screen | `change_password_screen.dart` | widget tests, API journey | pass |
| flutter | Stale "not found" message in the profile editor | `profile_settings_view_model.dart` | seen in browser, fixed, rebuilt | pass |
| flutter | Phone-width layout: nav labels, theme row, profile name | `solo_navigation_bar.dart`, `profile_screen.dart` | browser at 390 px | pass |
| flutter | Real map (OSM fallback) and Google Maps SDK wiring behind `GOOGLE_MAPS_API_KEY` | `trip_map.dart`, `core/config/*`, native files | analyze, tests, web builds with and without a key | compile only; Google render **not verified** |
| flutter | Connect Me and HelpMe screens aligned with the approved journeys | `connect_widgets.dart`, `help_me_widgets.dart` | widget tests; Connect Me send-request checked live | pass |
| flutter | Route line missing or shooting off the map on web: the polyline decoder used `~(result >> 1)`, which dart2js evaluates as an unsigned 32-bit value, so every negative step became about 4.29 billion | `route_map_preview.dart` | Reproduced by compiling the decoder with `dart compile js` and running it in node (point 1 became 6,829,005 deg); fixed with `-(result >> 1) - 1`; unit tests added (VM tests cannot catch this, so the fix was confirmed by the JS run and in the browser) | After the fix the wizard route-review map and full-screen map draw the real Google driving route (seen in the browser) |
| flutter | Saving a trip showed no confirmation and no error even though the server stored it: `POST /api/v1/trips` returns only `{outcome, tripId, rowVersion, warnings}` and the app tried to parse it as a full trip | `trip_planning_api_repository.dart` (create now reads the trip back with GET) | Browser: before the fix the wizard stayed on step 5 and a duplicate was created; after, the wizard shows "Trip saved" with View trip | pass |
| flutter | The Google map fitted only the stops, not the route | `trip_map.dart` | Browser: the whole route loop is in view | pass |

Commit SHAs: backend `6b6c594` (PR #31); Flutter `c204042` (PR #7), plus the Google Maps commit on
`feat/raviraj-google-maps-integration`.
