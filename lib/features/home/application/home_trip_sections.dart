import '../../trip_planning/domain/trip_models.dart';
import '../domain/entities/home_dashboard.dart';

/// Reuse the same real trip records as My Trips. Dates are Sri Lanka calendar
/// days, independent of the device time zone. No completed/cancelled/draft
/// trip is represented as upcoming.
HomeDashboard withTripSections(
  HomeTraveler traveler,
  Iterable<TripListItem> trips, {
  required DateTime now,
}) {
  final sriLankaNow = now.toUtc().add(const Duration(hours: 5, minutes: 30));
  final today = DateTime.utc(sriLankaNow.year, sriLankaNow.month, sriLankaNow.day);
  DateTime day(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  final upcoming = <HomeUpcomingTrip>[];
  final ongoing = <HomeUpcomingTrip>[];
  final pastSaved = <HomeUpcomingTrip>[];
  final seen = <String>{};
  for (final trip in trips) {
    if (!seen.add(trip.tripId)) continue;
    final start = day(trip.startDate);
    final end = day(trip.endDate);
    if (end.isBefore(start)) {
      throw const FormatException('Trip end precedes start.');
    }
    final status = trip.status.trim().toLowerCase();
    final item = HomeUpcomingTrip(
      tripId: trip.tripId,
      tripName: trip.title,
      startDate: start,
      endDate: end,
      districtName: trip.districtName,
      createdAtUtc: trip.createdAtUtc,
      updatedAtUtc: trip.updatedAtUtc,
      statusLabel: status == 'inprogress' ? 'In progress'
          : start.isBefore(today) ? 'Saved · Past date' : 'Upcoming',
    );
    if (status == 'inprogress') {
      ongoing.add(item);
    } else if (status == 'saved') {
      (start.isBefore(today) ? pastSaved : upcoming).add(item);
    }
  }
  int compare(HomeUpcomingTrip a, HomeUpcomingTrip b) {
    final date = a.startDate.compareTo(b.startDate);
    return date == 0 ? a.tripId.compareTo(b.tripId) : date;
  }
  upcoming.sort(compare);
  ongoing.sort(compare);
  pastSaved.sort((a, b) => compare(b, a));
  return HomeDashboard(
    traveler: traveler,
    upcomingTrips: List.unmodifiable(upcoming),
    ongoingTrips: List.unmodifiable(ongoing),
    pastSavedTrips: List.unmodifiable(pastSaved),
  );
}

/// Home preview: the next three unfinished plans by Sri Lanka travel date.
/// Previously started trips fill remaining slots; past saved plans stay in My Trips.
List<HomeUpcomingTrip> recentHomeTrips(HomeDashboard dashboard, {DateTime? now}) {
  final sriLankaNow = (now ?? DateTime.now()).toUtc().add(
    const Duration(hours: 5, minutes: 30),
  );
  final today = DateTime.utc(sriLankaNow.year, sriLankaNow.month, sriLankaNow.day);
  DateTime day(HomeUpcomingTrip trip) => DateTime.utc(
    trip.startDate.year, trip.startDate.month, trip.startDate.day,
  );
  final next = [
    ...?dashboard.upcomingTrips,
    ...dashboard.ongoingTrips,
  ].where((trip) => !day(trip).isBefore(today)).toList();
  next.sort((a, b) {
    final date = day(a).compareTo(day(b));
    return date != 0 ? date : a.tripId.compareTo(b.tripId);
  });
  final active = dashboard.ongoingTrips
      .where((trip) => day(trip).isBefore(today)).toList();
  active.sort((a, b) {
    final date = day(b).compareTo(day(a));
    return date != 0 ? date : a.tripId.compareTo(b.tripId);
  });
  return List.unmodifiable([...next, ...active].take(3));
}

/// First scheduled attraction, not the district centre or the departure pin.
TripStop? firstTripStop(Iterable<TripDay> days) {
  final ordered = days.toList()..sort((a, b) => a.dayNumber.compareTo(b.dayNumber));
  for (final day in ordered) {
    if (day.stops.isEmpty) continue;
    final stops = day.stops.toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return stops.first;
  }
  return null;
}
