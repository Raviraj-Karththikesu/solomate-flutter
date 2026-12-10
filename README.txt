SoloMate Screen 13 — Edit Existing Trip
Prerequisite: Google Trip Save & Start Update, then Screen 12 My Trips. This package replaces only the wizard and adds trip_edit_screen.dart. No new database or backend changes.

Existing saved/draft trip Edit actions now open the single edit layout. The form updates an in-memory TripDraft. Cancel closes without writing. District changes explicitly ask before clearing stops, reset public start/finish to the district centre, and let the user choose other public anchors under Start and finish. Add Place opens the existing discovery list; Done returns to the editor. Reorder enables drag handles on Day 1. Visit durations remain editable. Save Changes performs a new route estimate, checks the existing canSave policy, and uses the existing update/row-version path, followed by the existing success screen. Google photos and attribution are reused.

Day tabs represent the calendar dates; saved or freshly estimated arrival times are displayed only when applicable. After a route change, unscheduled stops are shown on Day 1 with pending times until recalculated. Additional days are view-only because the backend currently supports saving only a single scheduled day. No fabricated distances, arrival times, image upload or notification action. Trip cover is existing district artwork; mountain footer is decorative. No changes to new-trip wizard flow except shared back protection during saves.

Test: open a saved trip via My Trips > Edit Trip; change title, dates, interests, reorder and remove stops; Add Place > Done; save a valid one-day trip and reopen. Cancel an edit and verify database unchanged. Confirm district-change cancellation, unavailable route and stale row-version handling. Test 324px / 390px widths.

Dart and Flutter SDKs are unavailable in this packaging environment. Delimiter/source checks only; compile and test locally before use.
