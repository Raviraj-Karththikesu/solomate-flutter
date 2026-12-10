import 'package:geolocator/geolocator.dart';
import 'package:solomate_flutter/core/location/location_access.dart';

/// Why a GPS reading could not be obtained.
enum DeviceLocationProblem {
  permissionDenied,
  permissionDeniedForever,
  serviceDisabled,
  timeout,
  unavailable,
}

/// A GPS reading, or the reason there is none. Never a made-up position.
final class DeviceLocationResult {
  const DeviceLocationResult.fix({
    required double this.latitude,
    required double this.longitude,
    required double this.accuracyMeters,
    required DateTime this.capturedAt,
  }) : problem = null;

  const DeviceLocationResult.failure(DeviceLocationProblem this.problem)
    : latitude = null,
      longitude = null,
      accuracyMeters = null,
      capturedAt = null;

  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final DateTime? capturedAt;
  final DeviceLocationProblem? problem;

  bool get hasFix => problem == null;
}

/// Reads the device's current position once, on the traveler's request.
abstract interface class DeviceLocationProvider {
  Future<DeviceLocationResult> current();
}

/// Uses the platform location services (Android, iOS and the browser).
///
/// It asks for permission only when called, asks for the position once (no
/// background or continuous tracking), and treats a position of exactly 0,0 as
/// "no reading".
final class GeolocatorLocationProvider implements DeviceLocationProvider {
  const GeolocatorLocationProvider();

  @override
  Future<DeviceLocationResult> current() async {
    try {
      // Asks the standard way and offers Settings when blocked or off.
      await LocationAccessGuide.ensure(
        purpose: 'find helpers near you',
        interactive: true,
      );
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const DeviceLocationResult.failure(
          DeviceLocationProblem.serviceDisabled,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.deniedForever) {
        return const DeviceLocationResult.failure(
          DeviceLocationProblem.permissionDeniedForever,
        );
      }
      if (permission == LocationPermission.denied) {
        return const DeviceLocationResult.failure(
          DeviceLocationProblem.permissionDenied,
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      if (position.latitude == 0 && position.longitude == 0) {
        return const DeviceLocationResult.failure(
          DeviceLocationProblem.unavailable,
        );
      }

      return DeviceLocationResult.fix(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        capturedAt: position.timestamp,
      );
    } on Object catch (error) {
      final text = error.toString().toLowerCase();

      return DeviceLocationResult.failure(
        text.contains('time') || text.contains('timeout')
            ? DeviceLocationProblem.timeout
            : DeviceLocationProblem.unavailable,
      );
    }
  }
}
