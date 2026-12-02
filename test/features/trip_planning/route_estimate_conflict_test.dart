import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/trip_planning/domain/trip_models.dart';
import 'package:solomate_flutter/features/trip_planning/infrastructure/trip_planning_api_repository.dart';

final class _Transport implements ApiTransport {
  _Transport(this.response);

  final ApiResponse response;

  @override
  Future<ApiResponse> send(ApiRequest request) async => response;
}

TripPlanningApiRepository _repo(ApiResponse response) =>
    TripPlanningApiRepository(
      ApiClient(
        config: ApiConfig('https://localhost:7120'),
        transport: _Transport(response),
      ),
    );

Future<RouteEstimate> _estimate(TripPlanningApiRepository repo) =>
    repo.estimate(
      districtId: 'd',
      start: TripAnchor.all.first,
      destination: TripAnchor.all.first,
      startDate: DateTime(2026, 12, 20),
      endDate: DateTime(2026, 12, 21),
      stops: const [],
    );

const _conflict =
    '{"routeStatus":"Available","itineraryStatus":"Conflict","travelMode":"DRIVE",'
    '"distanceMeters":296945,"durationSeconds":26278,"encodedPolyline":"",'
    '"legResults":[],"proposedDays":[],"warnings":["Does not fit"],'
    '"calculatedAtUtc":"2026-12-02T03:00:00Z"}';

void main() {
  test('a 422 that carries a route becomes a conflicted estimate', () async {
    final estimate = await _estimate(
      _repo(const ApiResponse(statusCode: 422, body: _conflict)),
    );

    expect(estimate.isAvailable, isTrue);
    expect(estimate.isConflict, isTrue);
    expect(estimate.days, isEmpty);
    expect(estimate.durationSeconds, 26278);
    expect(estimate.warnings, ['Does not fit']);
  });

  test('a normal estimate is not a conflict', () async {
    final estimate = await _estimate(
      _repo(
        const ApiResponse(
          statusCode: 200,
          body:
              '{"routeStatus":"Available","itineraryStatus":"Complete","legResults":[],'
              '"proposedDays":[],"warnings":[]}',
        ),
      ),
    );

    expect(estimate.isConflict, isFalse);
  });

  test('a 422 without a route is still a failure', () async {
    await expectLater(
      _estimate(
        _repo(
          const ApiResponse(
            statusCode: 422,
            body: '{"title":"Invalid request","status":422}',
          ),
        ),
      ),
      throwsA(
        isA<ApiFailure>().having(
          (f) => f.kind,
          'kind',
          ApiErrorKind.validation,
        ),
      ),
    );
  });
}
