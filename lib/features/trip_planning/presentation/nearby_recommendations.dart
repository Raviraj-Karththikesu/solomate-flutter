import '../domain/trip_models.dart';

/// Rank curated attractions by actual local distance, then name and ID.
/// Selected interests are OR-matched, just like the district catalogue.
List<Attraction> nearbyRecommendations(
  Iterable<Attraction> candidates, {
  required Set<String> interestIds,
  required double radiusKm,
}) {
  final unique = <String, Attraction>{};
  if (!radiusKm.isFinite || radiusKm <= 0) return [];
  for (final place in candidates) {
    final distance = place.distanceKm;
    if (distance == null || !distance.isFinite || distance < 0 ||
        distance > radiusKm) continue;
    if (interestIds.isNotEmpty && !place.interestIds.any(interestIds.contains)) {
      continue;
    }
    final previous = unique[place.attractionId];
    if (previous == null || distance < previous.distanceKm!) {
      unique[place.attractionId] = place;
    }
  }
  return unique.values.toList()..sort((a, b) {
    final distance = a.distanceKm!.compareTo(b.distanceKm!);
    if (distance != 0) return distance;
    final name = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return name != 0 ? name : a.attractionId.compareTo(b.attractionId);
  });
}
