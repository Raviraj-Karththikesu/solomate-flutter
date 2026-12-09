/// Domain models for the authenticated Traveler Home dashboard.
/// A null [upcomingTrips] means that Trip Planning integration is unavailable;
/// an empty list means the source was available but returned no future trips.
final class HomeDashboard {
  const HomeDashboard({
    required this.traveler,
    required this.upcomingTrips,
    this.ongoingTrips = const [],
    this.pastSavedTrips = const [],
    this.tripListFailed = false,
  });

  final HomeTraveler traveler;
  final List<HomeUpcomingTrip>? upcomingTrips;
  final List<HomeUpcomingTrip> ongoingTrips;
  final List<HomeUpcomingTrip> pastSavedTrips;
  final bool tripListFailed;
}

final class HomeTraveler {
  const HomeTraveler({
    required this.userId,
    required this.fullName,
    this.photoUrl,
  });

  final String userId;
  final String fullName;

  /// Metadata only. Protected photo delivery is not yet activated.
  final String? photoUrl;
}

final class HomeUpcomingTrip {
  const HomeUpcomingTrip({
    required this.tripId,
    required this.tripName,
    required this.startDate,
    required this.endDate,
    this.districtName,
    this.createdAtUtc,
    this.updatedAtUtc,
    this.statusLabel = 'Upcoming',
  });

  final String tripId;
  final String tripName;
  final DateTime startDate;
  final DateTime endDate;
  final String? districtName;
  final DateTime? createdAtUtc;
  final DateTime? updatedAtUtc;
  final String statusLabel;
}

/// Immediate-use cover metadata. Never saved to disk or to the trip database.
final class HomeTripCover {
  const HomeTripCover({required this.photoUri, required this.placeName,
    this.credits = const []});
  final String photoUri;
  final String placeName;
  final List<Map<String, Object?>> credits;
}
