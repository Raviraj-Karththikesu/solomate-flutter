Screen 09 — Day-by-day itinerary
Requires the previous Screen 08 update and its dependencies (Screens 01/02/03/04/06/07).
Extract into the Flutter repository root with -Force. Four Dart files, no backend/database change.
Open Trip Plan Details -> Itinerary -> Day-by-day itinerary. Also available for saved trips from My Trips.
Day tabs show actual scheduled stops. View on Map opens the whole route, not a separately calculated day route. Add Place and Reorder open the existing whole-trip editors, which recalculate the schedule. Already saved trips show Saved; edit through the wizard. Live Google-only stops remain preview-only.
Day totals sum validated incoming road legs and the final leg on the last stop day; visit time is separately available when road estimates are missing. Breaks and waiting excluded. No invented values.
Run dart format, flutter analyze --no-fatal-infos lib/features/trip_planning, flutter test test/features/trip_planning, then start web. No Flutter/Dart SDK available in build environment here: compile/runtime/visual checks pending.
