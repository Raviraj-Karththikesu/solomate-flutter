import 'google_maps_loader_stub.dart'
    if (dart.library.js_interop) 'google_maps_loader_web.dart'
    as loader;

/// Loads the Google Maps JavaScript API on web when a key is configured. A
/// no-op on Android and iOS, where the native SDK reads the key itself.
Future<void> loadGoogleMapsIfConfigured(String apiKey) =>
    loader.loadGoogleMaps(apiKey);
