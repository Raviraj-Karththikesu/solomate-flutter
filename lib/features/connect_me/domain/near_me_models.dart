import '../../../shared/api/json_reader.dart';

/// A 0.1 degree grid. Only the cell indices leave the device.
final class NearbyArea {
  const NearbyArea(this.latitudeCell, this.longitudeCell);
  final int latitudeCell, longitudeCell;
  double get south => latitudeCell / 10 - 90;
  double get north => (latitudeCell + 1) / 10 - 90;
  double get west => longitudeCell / 10 - 180;
  double get east => (longitudeCell + 1) / 10 - 180;
  double get centerLatitude => (south + north) / 2;
  double get centerLongitude => (west + east) / 2;

  static NearbyArea? fromCells(Object? latitude, Object? longitude) {
    if (latitude is! int || longitude is! int || latitude < 0 ||
        latitude >= 1800 || longitude < 0 || longitude >= 3600) {
      return null;
    }
    return NearbyArea(latitude, longitude);
  }

  factory NearbyArea.fromPosition(double latitude, double longitude) {
    if (!latitude.isFinite || !longitude.isFinite || latitude < -90 ||
        latitude > 90 || longitude < -180 || longitude > 180) {
      throw const FormatException('Invalid device location');
    }
    return NearbyArea(((latitude + 90) * 10).floor().clamp(0, 1799).toInt(),
      ((longitude + 180) * 10).floor().clamp(0, 3599).toInt());
  }
}

final class NearMeState {
  const NearMeState(this.discoveryEnabled, this.expiresAt, this.retryAt, {this.area});
  final bool discoveryEnabled;
  final DateTime? expiresAt, retryAt;
  final NearbyArea? area;
  factory NearMeState.fromJson(Object? body) {
    final json = Json.map(body);
    final enabled = Json.boolean(json, 'discoveryEnabled');
    final expiry = Json.date(json, 'expiresAt');
    return NearMeState(enabled, expiry, Json.date(json, 'retryAt'),
      area: enabled && expiry != null
          ? NearbyArea.fromCells(json['latitudeCell'], json['longitudeCell'])
          : null);
  }
}

final class NearbyTraveler {
  const NearbyTraveler(this.id, this.name, this.country, this.verified);
  final String id, name, country;
  final bool verified;
  factory NearbyTraveler.fromJson(Map<String, Object?> json) => NearbyTraveler(
    Json.string(json, 'userId'), Json.string(json, 'fullName'),
    Json.string(json, 'country'), Json.boolean(json, 'emailVerified'));
}

final class NearMeResults {
  const NearMeResults(this.travelers, this.hasMore);
  final List<NearbyTraveler> travelers;
  final bool hasMore;
  factory NearMeResults.fromJson(Object? body) {
    final json = Json.map(body);
    return NearMeResults(Json.listOf(json['travelers'], NearbyTraveler.fromJson),
      Json.boolean(json, 'hasMore'));
  }
}
