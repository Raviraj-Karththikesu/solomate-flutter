import '../../trip_planning/domain/trip_models.dart';

/// Where a HelpMe request or helper availability is placed.
enum HelpLocationSource {
  /// Read from the device's GPS by the traveler's own action.
  gps,

  /// A place the traveler picked by hand. It is not a GPS reading.
  chosen,
}

/// A location with the facts the backend needs and the traveler should see.
/// Helpers only ever receive the approximate [label]; coordinates stay private.
final class HelpLocation {
  const HelpLocation({
    required this.latitude,
    required this.longitude,
    required this.label,
    required this.capturedAt,
    required this.source,
    this.accuracyMeters,
  });

  /// A hand-picked approved place. Captured now, but not a GPS fix.
  factory HelpLocation.chosen(TripAnchor place) => HelpLocation(
    latitude: place.latitude,
    longitude: place.longitude,
    label: place.name,
    capturedAt: DateTime.now().toUtc(),
    source: HelpLocationSource.chosen,
  );

  /// A real GPS fix. The label is the nearest approved area, because the app has
  /// no street-level lookup and must not invent an address.
  factory HelpLocation.fromGps({
    required double latitude,
    required double longitude,
    required double accuracyMeters,
    required DateTime capturedAt,
  }) => HelpLocation(
    latitude: latitude,
    longitude: longitude,
    label: 'Near ${TripAnchor.nearest(latitude, longitude).name}',
    capturedAt: capturedAt.toUtc(),
    source: HelpLocationSource.gps,
    accuracyMeters: accuracyMeters,
  );

  final double latitude;
  final double longitude;
  final String label;
  final DateTime capturedAt;
  final HelpLocationSource source;
  final double? accuracyMeters;

  bool get isGps => source == HelpLocationSource.gps;

  /// A GPS fix worse than this is shown with a warning.
  static const lowAccuracyMeters = 150.0;

  bool get isLowAccuracy =>
      isGps && (accuracyMeters ?? double.infinity) > lowAccuracyMeters;
}
