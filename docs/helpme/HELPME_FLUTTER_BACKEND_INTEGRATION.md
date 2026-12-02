# HelpMe Flutter and backend integration

* `HelpMeApiRepository.create` and `setAvailability` now send the picked `HelpLocation` (its own latitude, longitude, label and capture time). Before, the capture time was "now" and the position was always a hand-picked anchor.
* `HelpLocationPicker`: nothing is read until the traveler taps "Use my current location". A fix shows its accuracy (warning above 150 m) and a confirmation map. Denial, disabled services or timeout show a plain explanation, and the manual place dropdown stays (labelled "not GPS"). A reading of exactly 0,0 is rejected. It is a one-shot read with no background tracking.
* The GPS label is "Near <nearest approved area>". No address is invented.
* Android: ACCESS_FINE/COARSE_LOCATION. iOS: `NSLocationWhenInUseUsageDescription`.

Verification: `flutter analyze` clean, `flutter test` 260 passed, backend scripts run against the local SQL Server backend (https://localhost:7120).

Browser check (Flutter web, phone width, demo traveler): the picker renders in the request form. Tapping the button produced the "permission is blocked" message and the manual dropdown stayed usable. A successful GPS fix was NOT exercised in a browser or emulator.
