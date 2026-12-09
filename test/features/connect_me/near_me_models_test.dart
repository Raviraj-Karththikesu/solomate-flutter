import 'package:flutter_test/flutter_test.dart';
import '../../../lib/features/connect_me/domain/near_me_models.dart';

void main() {
  test('device coordinates become only coarse cells', () {
    final a = NearbyArea.fromPosition(6.81, 79.81);
    final b = NearbyArea.fromPosition(6.89, 79.89);
    expect(a.latitudeCell, b.latitudeCell);
    expect(a.longitudeCell, b.longitudeCell);
    expect(NearbyArea.fromPosition(6.91, 79.81).latitudeCell, isNot(a.latitudeCell));
    expect(NearbyArea.fromPosition(90, 180).latitudeCell, 1799);
    expect(() => NearbyArea.fromPosition(double.nan, 79), throwsFormatException);
  });
  test('grid bounds describe the shared area, not a device position', () {
    final area = NearbyArea.fromPosition(9.67, 80.03);
    expect(area.south, closeTo(9.6, 0.000001));
    expect(area.north, closeTo(9.7, 0.000001));
    expect(area.west, closeTo(80.0, 0.000001));
    expect(area.east, closeTo(80.1, 0.000001));
    expect(area.centerLatitude, closeTo(9.65, 0.000001));
    expect(area.centerLongitude, closeTo(80.05, 0.000001));
    expect(NearbyArea.fromCells(-1, 100), isNull);
    expect(NearbyArea.fromCells(100, 3600), isNull);
    expect(NearbyArea.fromCells(100.2, 100), isNull);
  });
  test('only active consent responses contain a usable area', () {
    final json = <String, Object?>{'discoveryEnabled': true,
      'expiresAt': '2030-01-01T00:00:00Z', 'latitudeCell': 996, 'longitudeCell': 2600};
    expect(NearMeState.fromJson(json).area?.latitudeCell, 996);
    expect(NearMeState.fromJson({...json, 'expiresAt': null}).area, isNull);
    expect(NearMeState.fromJson({...json, 'discoveryEnabled': false}).area, isNull);
    expect(NearMeState.fromJson({...json, 'longitudeCell': -1}).area, isNull);
  });
  test('consent state and actual result parsing', () {
    final state = NearMeState.fromJson({'discoveryEnabled': true, 'expiresAt': '2026-12-08T05:30:00Z', 'retryAt': '2026-12-08T05:30:00Z'});
    expect(state.discoveryEnabled, isTrue);
    expect(state.expiresAt, DateTime.utc(2026, 12, 8, 5, 30));
    final results = NearMeResults.fromJson({'travelers': [{'userId': 'test-id', 'fullName': 'Traveler', 'country': 'LK', 'emailVerified': true}], 'hasMore': false});
    expect(results.travelers.single.name, 'Traveler');
    expect(results.travelers.single.verified, isTrue);
    expect(results.hasMore, isFalse);
  });
}
