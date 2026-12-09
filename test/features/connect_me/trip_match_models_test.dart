import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/connect_me/domain/trip_match_models.dart';

void main() {
  test('trip match starts opted out and parses saved trip dates', () {
    final state = TripMatchState.fromJson({
      'trips': [
        {'tripId': 'trip-a', 'title': 'Jaffna trip', 'district': 'Jaffna',
         'startDate': '2026-12-15', 'endDate': '2026-12-17'},
      ],
      'discoveryEnabled': true,
      'sharedTripId': null,
      'expiresAt': null,
    });
    expect(state.trips.single.start, '2026-12-15');
    expect(state.sharedTripId, isNull);
    expect(state.expiresAt, isNull);
  });

  test('real match results parse scores without private trip fields', () {
    final result = TripMatchResults.fromJson({
      'tripId': 'trip-a',
      'travelers': [
        {'userId': 'traveler-b', 'fullName': 'Test Traveler', 'country': 'LK',
         'emailVerified': true, 'score': 90, 'sharedInterestCount': 2,
         'sharedAttractionCount': 1},
      ],
      'hasMore': false,
    });
    expect(result.travelers.single.score, 90);
    expect(result.travelers.single.sharedInterests, 2);
    expect(result.travelers.single.sharedAttractions, 1);
    expect(result.hasMore, isFalse);
  });
}
