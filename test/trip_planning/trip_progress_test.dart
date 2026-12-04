import 'package:flutter_test/flutter_test.dart';
import '../../lib/features/trip_planning/domain/trip_progress.dart';
import '../../lib/features/trip_planning/domain/trip_models.dart';

void main() {
  test('restores last selected current stop', () {
    expect(nextTripStopIndex(['Pending', 'Visited', 'Current', 'Skipped']), 2);
  });
  test('chooses earliest unresolved stop across days', () {
    expect(nextTripStopIndex(['Visited', 'Skipped', 'Pending', 'Pending']), 2);
  });
  test('resolved itinerary never selects an already visited stop', () {
    expect(nextTripStopIndex(['Visited', 'Skipped']), -1);
    expect(nextTripStopIndex([]), -1);
    expect(isOpenTripStop('Unknown'), false);
  });
  test('copy preserves stop identity and plan', () {
    const stop = TripStop(tripStopId: 'stop', attractionId: 'place',
      attractionName: 'Example', sortOrder: 2, visitMinutes: 30);
    final visited = stop.withStatus('Visited');
    expect(stop.stopStatus, 'Pending');
    expect(visited.stopStatus, 'Visited');
    expect(visited.tripStopId, stop.tripStopId);
    expect(visited.visitMinutes, 30);
  });
}
