import 'package:flutter_test/flutter_test.dart';
import '../../lib/features/trip_planning/domain/trip_models.dart';
import '../../lib/features/trip_planning/presentation/nearby_recommendations.dart';

Attraction place(String id, double? distance, List<String> interests) =>
    Attraction(attractionId: id, districtId: 'district-$id', name: id,
      distanceKm: distance, interestIds: interests);

void main() {
  final places = [place('far', 11, ['nature']), place('beach', 3, ['beach']),
    place('near', 1, ['nature']), place('edge', 10, ['nature']),
    place('unknown', null, ['nature']), place('invalid', double.nan, ['nature']),
    place('near', 2, ['nature'])];
  test('nearest matches across districts, exact radius, deduplicated', () {
    expect(nearbyRecommendations(places, interestIds: {'nature'}, radiusKm: 10)
      .map((p) => p.attractionId), ['near', 'edge']);
  });
  test('empty interests include all categories; OR semantics for multiple interests', () {
    for (final ids in [<String>{}, {'beach', 'nature'}]) {
      expect(nearbyRecommendations(places, interestIds: ids, radiusKm: 5)
        .map((p) => p.attractionId), ['near', 'beach']);
    }
  });
  test('no matching interests do not silently return unrelated places', () {
    expect(nearbyRecommendations(places, interestIds: {'food'}, radiusKm: 50), isEmpty);
  });
}
