SOLOMATE TRIP PLANNING — SCREEN 14 & CUMULATIVE FRONTEND UPDATE

Scope: all 17 Dart source files from the latest available Trip Planning source
and Screens 02–13 update packages, including the Google trip persistence
client and removal of Screen 09. Adds trip_navigation_view.dart and updates
trip_detail_screen.dart, trip_wizard_screen.dart, trip_saved_screen.dart and
trips_tab.dart for the final navigation flow. Includes the two reference
attraction artwork files from the earlier Screen 01 package.

PRECONDITIONS
- Install the earlier Google Trip Save Start Update BACKEND and its database
  migration successfully. This package does not add or reapply any migration.
- Keep the existing Flutter project, shared API/auth, home destination widgets,
  assets declarations, dependencies, and local Maps configuration.
- Back up local edits. This is a cumulative replacement of Trip Planning files,
  not an update to other modules. Do not reapply older UI ZIPs afterward.
- Delete the obsolete trip_day_itinerary_screen.dart if it still exists.

NAVIGATION CHANGES
- Saved trip Start calls the existing authenticated lifecycle endpoint;
  server-confirmed InProgress status displays the new active-trip dashboard.
- Opening an existing InProgress trip from My Trips resumes the dashboard.
- Start directly from a draft saves, starts, then reloads actual saved details.
  If the start request fails, the saved-trip screen provides a retry path.
- End Trip requests confirmation and calls complete with the saved row version.
  The completed trip returns to read-only details; backing out refreshes My Trips.
- Edit Save returns to the previous screen, which refreshes the updated trip.
- System back in the wizard follows the preceding step (Add Place in editor
  returns to the editor), instead of leaving the whole wizard.
- Saved confirmation My Trips returns to the existing trip list when created
  from My Trips, otherwise opens a standalone TripsTab. Shared app shell
  navigation has not been modified.
- Screen 09 remains removed.

SCREEN 14
Shows the planned road route, selected stop, incoming leg estimates, terrain
and normal maps, map controls, full-screen map, stop cards, credits, stop
picker, itinerary view, and Start Navigation / End Trip actions. Google Maps
handles live turn-by-turn navigation externally; no fake live GPS marker, turn
instruction, live ETA, automatic arrival or background tracking. Selection of
next stop is manual and is not persisted as stop completion. Map shows the
whole trip polyline; the server does not provide per-leg polyline geometry.
Unavailable route/coordinates/photos are handled explicitly. No new backend
changes, no key changes, no database changes.

RUN / VERIFY ON WINDOWS
From solomate-flutter:
  dart format lib/features/trip_planning
  flutter analyze --no-fatal-infos lib/features/trip_planning
  flutter test test/features/trip_planning
  flutter test
  powershell -ExecutionPolicy Bypass -File ..\solomate-backend\local-dev\start-flutter-web.ps1
Use the existing backend startup script with GoogleMaps__Places__Enabled=true.
Do not rerun setup.ps1. If the prior persistence migration failed, resolve
that before testing Save or Start.

MANUAL ACCEPTANCE (one-day trip, 2–3 nearby places; then repeat for mixed stops)
1. My Trips > Create Trip > Screen 01. Choose district, radius and interests.
   Apply Filter; ensure expected real results and photos; test Reset.
2. Plan Trip > provide trip name, date and destination > Screen 02.
   Select a place, View > Screen 03; Back and Add to Trip preserve selection.
3. Add Selected Places > Screen 04. Reorder, remove, Add More, return;
   verify selected IDs and count. Calculate or Create Trip Plan.
4. Screen 06 itinerary: verify actual arrival times. Toggle Screen 07 Map
   View, route and pins. Edit Plan returns to Screen 04. Recreate estimate.
5. Save Trip Plan > Screen 08. Switch Summary/Itinerary. Save Trip > confirmed
   saved page. Click My Trips > Screen 12; reopen and verify selected places.
6. Edit Trip > Screen 13. Cancel after changes and verify original saved trip.
   Edit again, change title and order, Save Changes > existing details updated.
7. Start Trip > Confirm. Check server status InProgress and Screen 14.
   Select a stop, Trip Stops, View Itinerary, map controls, Start Navigation.
   External Google Maps directions should target the chosen place.
8. Back to My Trips; Active filter, Resume trip should open Screen 14 again.
   End Trip > Confirm > Completed read-only details, then Completed list.
9. Repeat direct Start from unsaved review, failed-start retry, and a route
   conflict. Verify no duplicate trip, no fake distance and no silent save.
10. Restart backend and browser; verify saved/active/completed trip persists.
11. Test at 324px and 390px mobile widths and desktop. Check console and
    Flutter terminal. Check normal catalogue trips and shared modules too.

VERIFICATION SCOPE
A static delimiter scan, intra-feature import check and navigation wiring
assertions passed for all 17 Dart files. This is not Dart compilation or
runtime verification. Flutter, .NET, SQL Server and the full app shell are
not available in this environment. Latest local user edits were not supplied;
this package is based on the previous generated packages. The previous save
migration and API contracts remain unverified in the actual running app.
Scheduled stops across multiple days, embedded navigation, notification bell,
shared bottom tabs, exact visual reproduction and all unavailable provider
fields remain outside this update.
