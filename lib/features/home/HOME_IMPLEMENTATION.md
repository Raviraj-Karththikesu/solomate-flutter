# SoloMate Home — Flutter STEP 04

Feature-only implementation following Clean Architecture + MVVM + DDD.

## Implemented

- Read-only `GET /api/v1/me/home` repository using the injected central `ApiClient`.
- Strict deserialization of `ApiResponse<HomeDashboardResponse>` (`success`, `data`, `traveler`, `upcomingTrips`).
- The backend's `upcomingTrips: null` (not available) stays different from `[]` (available, empty).
- Responsive premium cream/forest/lime Home UI, stateful ViewModel, safe error/retry, no fake counters.
- Optional Trip/Profile callbacks rendered only when a parent has wired an approved route.
- Isolated, explicitly labeled design preview (no login, no real HTTP, no invented trip data).
- Feature unit/widget tests; no additional dependencies or shared infrastructure changes.

## View integration (after lead-approved root wiring)

At the lead-owned composition boundary, construct:

```dart
final services = SoloServicesScope.of(context).services;
final vm = HomeDashboardViewModel(
  GetHomeDashboard(HomeDashboardApiRepository(services.protectedApi)),
);
```

Dispose the ViewModel when the owning integrated screen is disposed. Do NOT edit
`lib/main.dart`, `lib/app/`, `lib/core/`, `lib/shared/` or `pubspec.yaml` to
activate live navigation independently. The existing `SoloServices.disabled()`
remains in effect, and the backend Controller's `[NonController]` is gated.

## Run

From repository root:

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter run -d web-server --web-port=8080 --dart-define=SOLOMATE_API_ORIGIN=https://localhost:7120
```

For an accurately sized browser preview, set responsive viewport to 390x844.

## Deferred

- Live auth / root routes / activated backend endpoint (require lead integration).
- Upcoming Trip Planning source and trip-detail navigation.
- Protected user-photo delivery and centrally approved scenic-photo assets.
- Other modules and shared navigation.
