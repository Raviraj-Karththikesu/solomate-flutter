import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/trip_planning/presentation/route_map_preview.dart';

void main() {
  test('decodes the documented Google example, including negative deltas', () {
    // From the Google encoded polyline algorithm documentation.
    final points = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');

    expect(points, hasLength(3));
    expect(points[0].$1, closeTo(38.5, 1e-5));
    expect(points[0].$2, closeTo(-120.2, 1e-5));
    expect(points[1].$1, closeTo(40.7, 1e-5));
    expect(points[1].$2, closeTo(-120.95, 1e-5));
    expect(points[2].$1, closeTo(43.252, 1e-5));
    expect(points[2].$2, closeTo(-126.453, 1e-5));
  });

  test('a route that steps back on itself stays near its start', () {
    // First point then small negative steps: every point must stay within a few km.
    final points = decodePolyline('miii@qwjfNTN');

    for (final (lat, lng) in points) {
      expect((lat - 6.9344).abs(), lessThan(0.1));
      expect((lng - 79.85).abs(), lessThan(0.1));
    }
  });

  test('truncated input is rejected', () {
    expect(() => decodePolyline('_p~iF~ps|U_'), throwsFormatException);
  });
}
