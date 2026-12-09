import 'dart:math' as math;

import 'destination_catalog.dart';

final class PopularDestination {
  const PopularDestination({required this.id, required this.name,
    required this.address, required this.latitude, required this.longitude,
    required this.rating, required this.reviewCount, this.mapsUri,
    this.photoName, this.photoMapsUri, this.credits = const [], this.catalogue});

  final String id, name, address;
  final double latitude, longitude, rating;
  final int reviewCount;
  final String? mapsUri, photoName, photoMapsUri;
  final List<Map<String, Object?>> credits;
  final Destination? catalogue;

  static List<Map<String, Object?>> _rows(Object? value) => value is List
      ? value.whereType<Map>().map((row) => Map<String, Object?>.from(row)).toList()
      : const [];

  static String? _string(Object? value) => value is String && value.trim().isNotEmpty ? value : null;

  static PopularDestination? decode(Map<String, Object?> data, List<Destination> catalogue) {
    final id = _string(data['placeId']), name = _string(data['name']);
    final lat = data['latitude'], lng = data['longitude'], rating = data['rating'], count = data['reviewCount'];
    if (id == null || name == null || lat is! num || lng is! num || rating is! num || count is! int ||
        !lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180 ||
        !rating.isFinite || rating < 4 || rating > 5 || count < 1) return null;
    final photo = data['photo'];
    return PopularDestination(id: id, name: name, address: _string(data['address']) ?? 'Sri Lanka',
      latitude: lat.toDouble(), longitude: lng.toDouble(), rating: rating.toDouble(), reviewCount: count,
      mapsUri: _string(data['googleMapsUri']), photoName: photo is Map ? _string(photo['name']) : null,
      photoMapsUri: _string(data['photoMapsUri']),
      credits: [..._rows(data['attributions']), if (photo is Map) ..._rows(photo['authors'])],
      catalogue: matchCatalogueDestination(id, name, lat.toDouble(), lng.toDouble(), catalogue));
  }
}

// Exact provider identity, or a unique exact normalized name within 1 km.
// Ambiguous names and unmatched places do not get a save button.
Destination? matchCatalogueDestination(String id, String name, double lat, double lng, List<Destination> items) {
  final direct = items.where((d) => d.attraction.googlePlaceId == id).toList();
  if (direct.isNotEmpty) return direct.length == 1 ? direct.single : null;
  String norm(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  final normalized = norm(name);
  if (normalized.isEmpty) return null;
  final matches = items.where((d) {
    final a = d.attraction;
    if (a.googlePlaceId != null || norm(d.name) != normalized || a.latitude == null || a.longitude == null) return false;
    final dy = (a.latitude! - lat) * 111.2;
    final dx = (a.longitude! - lng) * 111.2 * math.cos(lat * math.pi / 180);
    return dx * dx + dy * dy <= 1;
  }).toList();
  return matches.length == 1 ? matches.single : null;
}
