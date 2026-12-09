# Profile & Settings — Phase 2 feature-owned collections

Only feature-local files are added. The shared app, router, session, theme, packages and other team modules remain unchanged.

## Production integration boundary

The project lead owns final route registration. Feature composition may inject the common protected API client through the existing `SoloServicesScope` and construct:

```dart
ProfileCollectionsViewModel(
  ProfileCollectionsUseCases(
    ProfileCollectionsApiRepository(services.protectedApi),
  ),
)
```

Then navigate locally to `ProfileCollectionsHubView(viewModel: collectionsViewModel)` from an approved feature entry point. Do not create `ApiClient`, `SessionStore` or HTTP transports inside these feature modules. Do not activate public login, external services or auth from the preview.

`profile_collections_preview.dart` is an isolated visual-only preview with empty fixture data. It must not be mistaken for live backend behavior.

### Current server capabilities

- `/api/v1/me/emergency-contacts` — actual owner-scoped CRUD
- `/api/v1/me/interests` — returns current selections and can replace them; not a catalogue endpoint
- `/api/v1/me/saved-places` — owner-scoped saved list and removal
- `/api/v1/me/saved-places/{id}` PUT can be invoked by a future approved attraction picker, but no fake add-place button is shown.

Travel interest addition awaits an approved interest-catalogue selector. Saved place additions await an approved attraction selector. Profile photo storage, discovery privacy, Helping Mode mutations, upcoming trips, real login and central app activation remain gated.

### Verification commands

```
flutter analyze --no-pub
flutter test --no-pub test/features/profile_settings
flutter test --no-pub
```

Tests must be run locally by the user. This archive has not been executed in Flutter inside the assistant environment.
