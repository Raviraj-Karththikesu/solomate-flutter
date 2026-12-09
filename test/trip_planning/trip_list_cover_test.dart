import 'package:flutter_test/flutter_test.dart';
import '../../lib/features/trip_planning/domain/trip_models.dart';
import '../../lib/features/trip_planning/presentation/trip_list_cover.dart';

TripStop stop(String id, int order) => TripStop(tripStopId: id,
  attractionId: id, attractionName: id, sortOrder: order, visitMinutes: 30);

void main() {
  final date = DateTime.utc(2026, 12, 5);
  test('cover uses earliest nonempty day and lowest stop sort order', () {
    final days = [
      TripDay(dayNumber: 3, localDate: date, stops: [stop('later', 1)]),
      TripDay(dayNumber: 1, localDate: date, stops: []),
      TripDay(dayNumber: 2, localDate: date,
        stops: [stop('second', 2), stop('first', 1)]),
    ];
    expect(firstTripListCoverStop(days)?.tripStopId, 'first');
    expect(days.first.dayNumber, 3);
    expect(days.last.stops.first.tripStopId, 'second');
  });
  test('no stops gives no cover destination', () {
    expect(firstTripListCoverStop([]), isNull);
    expect(firstTripListCoverStop([
      TripDay(dayNumber: 1, localDate: date, stops: []),
    ]), isNull);
  });
}
