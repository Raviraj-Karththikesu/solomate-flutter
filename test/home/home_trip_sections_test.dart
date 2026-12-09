import 'package:flutter_test/flutter_test.dart';
import '../../lib/features/home/application/home_trip_sections.dart';
import '../../lib/features/home/domain/entities/home_dashboard.dart';
import '../../lib/features/trip_planning/domain/trip_models.dart';

const traveler = HomeTraveler(userId: 'test-owner', fullName: 'Test Traveler');
TripListItem trip(String id, String status, int day) => TripListItem(
  tripId: id, title: id, districtName: 'Jaffna',
  startDate: DateTime.utc(2026, 12, day),
  endDate: DateTime.utc(2026, 12, day + 1),
  status: status, totalDays: 2, totalStops: 1,
);

void main() {
  test('all future/today saved trips sorted; ongoing and past saved separate', () {
    final dashboard = withTripSections(traveler, [
      trip('future4', 'Saved', 10), trip('future2', 'Saved', 6),
      trip('today', 'Saved', 4), trip('future3', 'Saved', 8),
      trip('active', 'InProgress', 2), trip('past', 'Saved', 3),
      trip('completed', 'Completed', 6), trip('cancelled', 'Cancelled', 7),
      trip('draft', 'Draft', 8), trip('today', 'Saved', 4),
    ], now: DateTime.utc(2026, 12, 3, 19)); // Dec 4 in Sri Lanka.
    expect(dashboard.upcomingTrips!.map((t) => t.tripId),
        ['today', 'future2', 'future3', 'future4']);
    expect(dashboard.ongoingTrips.single.tripId, 'active');
    expect(dashboard.pastSavedTrips.single.tripId, 'past');
    expect(dashboard.upcomingTrips!.first.districtName, 'Jaffna');
  });
  test('empty successful result stays distinct from failure', () {
    final dashboard = withTripSections(traveler, [], now: DateTime.utc(2026, 12, 4));
    expect(dashboard.upcomingTrips, isEmpty);
    expect(dashboard.tripListFailed, isFalse);
    expect(dashboard.ongoingTrips, isEmpty);
  });
}
