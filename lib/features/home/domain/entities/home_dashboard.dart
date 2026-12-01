/// Domain models for the authenticated Traveler Home dashboard.
/// A null [upcomingTrips] means that Trip Planning integration is unavailable;
/// an empty list means the source was available but returned no future trips.
final class HomeDashboard {
  const HomeDashboard({required this.traveler, required this.upcomingTrips});

  final HomeTraveler traveler;
  final List<HomeUpcomingTrip>? upcomingTrips;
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
  });

  final String tripId;
  final String tripName;
  final DateTime startDate;
  final DateTime endDate;
}
