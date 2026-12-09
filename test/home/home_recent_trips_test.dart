import 'package:flutter_test/flutter_test.dart';
import '../../lib/features/home/application/home_trip_sections.dart';
import '../../lib/features/home/domain/entities/home_dashboard.dart';
import '../../lib/features/trip_planning/domain/trip_models.dart';

const traveler = HomeTraveler(userId: 'owner', fullName: 'Traveler');
TripListItem trip(String id, String status, int created, int start) => TripListItem(
  tripId: id, title: id, districtName: 'Jaffna',
  startDate: DateTime.utc(2026, 12, start), endDate: DateTime.utc(2026, 12, start),
  createdAtUtc: DateTime.utc(2026, 11, created),
  status: status, totalDays: 1, totalStops: 1,
);
TripStop stop(String id, int order) => TripStop(tripStopId: id, attractionId: id,
  attractionName: id, sortOrder: order, visitMinutes: 30);

void main() {
  final now = DateTime.utc(2026, 12, 4);
  test('next three travel dates, not creation dates; excludes closed and past saved', () {
    final dashboard = withTripSections(traveler, [
      trip('later', 'Saved', 30, 29), trip('active', 'InProgress', 5, 2),
      trip('today', 'Saved', 1, 4), trip('past', 'Saved', 6, 1),
      trip('second', 'InProgress', 8, 11), trip('third', 'Saved', 3, 17),
      trip('complete', 'Completed', 9, 5), trip('cancel', 'Cancelled', 10, 5),
      trip('draft', 'Draft', 11, 5),
    ], now: now);
    final recent = recentHomeTrips(dashboard, now: now);
    expect(recent.map((t) => t.tripId), ['today', 'second', 'third']);
    expect(recent.map((t) => t.statusLabel), ['Upcoming', 'In progress', 'Upcoming']);
    expect(dashboard.upcomingTrips!.length, 3);
    expect(dashboard.pastSavedTrips.single.tripId, 'past');
  });
  test('older active trips fill unused slots, newest scheduled start first', () {
    final dashboard = withTripSections(traveler, [
      trip('future', 'Saved', 1, 12), trip('old-active', 'InProgress', 6, 1),
      trip('new-active', 'InProgress', 5, 3), trip('past', 'Saved', 9, 2),
    ], now: now);
    expect(recentHomeTrips(dashboard, now: now).map((t) => t.tripId),
        ['future', 'new-active', 'old-active']);
  });
  test('same start date has deterministic ordering; Sri Lanka midnight is respected', () {
    final boundary = DateTime.utc(2026, 12, 3, 18, 30);
    final dashboard = withTripSections(traveler, [
      trip('z', 'Saved', 5, 4), trip('a', 'Saved', 1, 4),
      trip('yesterday', 'Saved', 9, 3),
    ], now: boundary);
    expect(recentHomeTrips(dashboard, now: boundary).map((t) => t.tripId), ['a', 'z']);
  });
  test('empty trip list is empty', () {
    expect(recentHomeTrips(withTripSections(traveler, [], now: now), now: now), isEmpty);
  });
  test('first stop by day and sort order, skipping empty days', () {
    final date = DateTime.utc(2026, 12, 5);
    expect(firstTripStop([
      TripDay(dayNumber: 3, localDate: date, stops: [stop('later', 1)]),
      TripDay(dayNumber: 1, localDate: date, stops: []),
      TripDay(dayNumber: 2, localDate: date, stops: [stop('second', 2), stop('first', 1)]),
    ])?.tripStopId, 'first');
    expect(firstTripStop([]), isNull);
  });
}
