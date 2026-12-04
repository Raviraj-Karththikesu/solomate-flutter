/// Domain models for Trip Planning (Task 01). Plain data only.
library;

final class CatalogueItem {
  const CatalogueItem({required this.id, required this.name});

  final String id;
  final String name;
}

/// Manual starting points. GPS is optional in the spec, so travelers choose an
/// anchor when they do not share their location.
final class TripAnchor {
  const TripAnchor(this.name, this.latitude, this.longitude);

  final String name;
  final double latitude;
  final double longitude;

  static const all = <TripAnchor>[
    TripAnchor('Colombo Fort', 6.9344, 79.8503),
    TripAnchor('Kandy city', 7.2906, 80.6337),
    TripAnchor('Galle Fort', 6.0268, 80.2170),
    TripAnchor('Nuwara Eliya', 6.9497, 80.7891),
    TripAnchor('Ella', 6.8667, 81.0466),
    TripAnchor('Anuradhapura', 8.3114, 80.4037),
    TripAnchor('Sigiriya', 7.9570, 80.7603),
    TripAnchor('Trincomalee', 8.5874, 81.2152),
    TripAnchor('Jaffna', 9.6615, 80.0255),
    TripAnchor('Mirissa', 5.9480, 80.4590),
  ];

  /// Finds the anchor closest to a saved coordinate (used when editing a trip).
  static TripAnchor nearest(double latitude, double longitude) {
    TripAnchor best = all.first;
    var bestDistance = double.infinity;

    for (final anchor in all) {
      final dLat = anchor.latitude - latitude;
      final dLng = anchor.longitude - longitude;
      final distance = dLat * dLat + dLng * dLng;

      if (distance < bestDistance) {
        bestDistance = distance;
        best = anchor;
      }
    }

    return best;
  }
}

final class Attraction {
  const Attraction({
    required this.attractionId,
    required this.districtId,
    required this.name,
    this.description,
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.defaultVisitMinutes,
    this.openingHours,
    this.interestIds = const [],
    this.imageUrl,
  });

  final String attractionId;
  final String districtId;
  final String name;
  final String? description;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;
  final int? defaultVisitMinutes;
  final String? openingHours;
  final List<String> interestIds;

  /// First photo an administrator added (`/api/v1/attractions/{id}/photos/{mediaId}`).
  final String? imageUrl;
}

final class TripListItem {
  const TripListItem({
    required this.tripId,
    required this.title,
    required this.districtName,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.totalDays,
    required this.totalStops,
    this.totalDistanceMeters,
    this.totalTravelDurationSeconds,
  });

  final String tripId;
  final String title;
  final String districtName;
  final DateTime startDate;
  final DateTime endDate;
  final String status;
  final int totalDays;
  final int totalStops;
  final int? totalDistanceMeters;
  final int? totalTravelDurationSeconds;
}

final class TripStop {
  const TripStop({
    required this.tripStopId,
    required this.attractionId,
    required this.attractionName,
    required this.sortOrder,
    required this.visitMinutes,
    this.arrival,
    this.departure,
    this.notes,
  });

  final String tripStopId;
  final String attractionId;
  final String attractionName;
  final int sortOrder;
  final int visitMinutes;
  final DateTime? arrival;
  final DateTime? departure;
  final String? notes;
}

final class TripDay {
  const TripDay({
    required this.dayNumber,
    required this.localDate,
    required this.stops,
  });

  final int dayNumber;
  final DateTime localDate;
  final List<TripStop> stops;
}

final class TripDetails {
  const TripDetails({
    required this.tripId,
    required this.title,
    required this.districtId,
    required this.districtName,
    required this.startName,
    required this.startLatitude,
    required this.startLongitude,
    required this.destinationName,
    required this.destinationLatitude,
    required this.destinationLongitude,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.interestIds,
    required this.days,
    required this.rowVersion,
    this.totalDistanceMeters,
    this.totalTravelDurationSeconds,
    this.warnings = const [],
  });

  final String tripId;
  final String title;
  final String districtId;
  final String districtName;
  final String startName;
  final double startLatitude;
  final double startLongitude;
  final String destinationName;
  final double destinationLatitude;
  final double destinationLongitude;
  final DateTime startDate;
  final DateTime endDate;
  final String status;
  final List<String> interestIds;
  final List<TripDay> days;
  final String rowVersion;
  final int? totalDistanceMeters;
  final int? totalTravelDurationSeconds;
  final List<String> warnings;

  int get totalStops => days.fold(0, (sum, day) => sum + day.stops.length);

  bool get canStart => status == 'Saved' || status == 'Draft';
  bool get canComplete => status == 'InProgress';
  bool get isFinished => status == 'Completed' || status == 'Cancelled';
}

final class ProposedStop {
  const ProposedStop({
    required this.attractionId,
    required this.attractionName,
    required this.sortOrder,
    required this.visitMinutes,
    this.arrival,
    this.departure,
    this.warnings = const [],
  });

  final String attractionId;
  final String attractionName;
  final int sortOrder;
  final int visitMinutes;
  final DateTime? arrival;
  final DateTime? departure;
  final List<String> warnings;
}

final class ProposedDay {
  const ProposedDay({
    required this.dayNumber,
    required this.localDate,
    required this.stops,
    this.warnings = const [],
  });

  final int dayNumber;
  final DateTime localDate;
  final List<ProposedStop> stops;
  final List<String> warnings;
}

final class RouteLeg {
  const RouteLeg({
    required this.legNumber,
    required this.status,
    this.fromAttractionId,
    this.toAttractionId,
    this.distanceMeters,
    this.durationSeconds,
  });

  final int legNumber;
  final String status;
  final String? fromAttractionId;
  final String? toAttractionId;
  final int? distanceMeters;
  final int? durationSeconds;
}

final class RouteEstimate {
  const RouteEstimate({
    required this.routeStatus,
    required this.legs,
    required this.days,
    required this.warnings,
    this.itineraryStatus = 'Complete',
    this.distanceMeters,
    this.durationSeconds,
    this.encodedPolyline,
    this.calculatedAt,
  });

  final String routeStatus;

  /// "Complete" when the stops fit the dates; "Conflict" when the route exists
  /// but the visits cannot be scheduled inside the chosen days.
  final String itineraryStatus;
  final List<RouteLeg> legs;
  final List<ProposedDay> days;
  final List<String> warnings;
  final int? distanceMeters;
  final int? durationSeconds;
  final String? encodedPolyline;
  final DateTime? calculatedAt;

  bool get isAvailable => routeStatus.toLowerCase() == 'available';

  bool get isConflict => itineraryStatus.toLowerCase() == 'conflict';
}

/// A stop the traveler has picked while planning.
final class DraftStop {
  DraftStop(this.attraction, {int? visitMinutes})
    : visitMinutes = visitMinutes ?? attraction.defaultVisitMinutes ?? 60;

  final Attraction attraction;
  int visitMinutes;
}

String formatDistance(int? meters) {
  if (meters == null) return 'n/a';
  return meters >= 1000
      ? '${(meters / 1000).toStringAsFixed(1)} km'
      : '$meters m';
}

String formatDuration(int? seconds) {
  if (seconds == null) return 'n/a';
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}

String formatDay(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String formatClock(DateTime? value) {
  if (value == null) return '--:--';
  final local = value.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
