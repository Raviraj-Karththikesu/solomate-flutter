SoloMate – itinerary preview (reference 06)
Requires installed Screens03_04_Details_Review update and its existing Screen02 backend.
Stop Flutter. Extract into the Flutter repository root. Replaces trip_wizard_screen.dart; adds trip_itinerary_preview.dart.
Run dart format lib/features/trip_planning, flutter analyze --no-fatal-infos lib/features/trip_planning, flutter test test/features/trip_planning.
Restart existing frontend script. Backend and database unchanged.
Test: choose places, Create Trip Plan, verify actual scheduled arrival times (Sri Lanka), visit time, itinerary/map switch, details navigation, edit, summary, and conflict recovery.
Save Trip Plan continues to the existing confirmation screen for catalogue-only trips. Google-only stops remain preview-only. Road + visit time excludes breaks. Existing banner reused, bottom navigation/notification integration not included.
Source inspection and archive verification only; no Dart/Flutter SDK here.
