# SoloMate — Rasath Profile & Settings Phase 1

Ownership: `lib/features/profile_settings/` plus the feature's own tests.
Foundation baseline: `bd243d7c0b5b7d038bc79c761bb5af80ee17e1be`.

This is the first independently runnable portion of Profile & Settings:
- Traveler profile GET, POST and PUT; optimistic row-version included in PUT.
- Profile-first UI with actual Edit and Create actions.
- Language and theme preference GET/PUT, stored as settings only; no global theme mutation.
- Helping Mode GET contract; mutations remain HelpMe-owned and gated.
- Separate **labeled design preview**; no real login, no live API or app routing activation.
- DTO and ViewModel tests.

Pending phases: emergency-contact CRUD, saved places, interests, My Trips adapter, shared photo storage, discovery privacy and root app route registration. These should not appear as fake working actions. Do not add packages or modify root/theme/router.

The root app still constructs `SoloServices.disabled()` and HomeProfileSettingsController is gated. After approved activation, composition may inject `ProfileSettingsApiRepository(services.protectedApi)` and register this view through the lead-controlled route feature builder. Do not bypass central authentication.

Run feature preview separately:
`flutter run -d chrome -t lib/features/profile_settings/presentation/views/profile_settings_preview.dart --web-port=8081`

Verify with `flutter analyze --no-pub` and `flutter test --no-pub`.
