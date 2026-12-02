/// Google Maps configuration. The key is supplied at build time and never lives
/// in source control:
///
///   flutter run --dart-define=GOOGLE_MAPS_API_KEY=YOUR_KEY
///
/// Android reads the same value from the Gradle property GOOGLE_MAPS_API_KEY
/// (for example in ~/.gradle/gradle.properties), iOS from the
/// GOOGLE_MAPS_API_KEY build setting. With no key the app uses the labelled
/// OpenStreetMap fallback, so nothing pretends to be Google Maps.
abstract final class MapsConfig {
  static const googleApiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  static bool get hasGoogleKey => googleApiKey.isNotEmpty;
}
