import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/features/home/infrastructure/dtos/home_dashboard_dto.dart';
import 'package:solomate_flutter/features/home/infrastructure/repositories/home_dashboard_api_repository.dart';

const _id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _tripId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

Map<String, Object?> response({Object? upcomingTrips, bool success = true}) => {
  'success': success,
  'message': 'Operation completed successfully.',
  'data': {
    'traveler': {'userId': _id, 'fullName': 'Asha Kumar', 'photoUrl': null},
    'upcomingTrips': upcomingTrips,
  },
};

final class _FakeTransport implements ApiTransport {
  _FakeTransport(this.payload);

  final Object? payload;
    final requests = <ApiRequest>[];

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);
    final body = request.uri.path == '/api/v1/trips'
        ? {'items': <Object?>[], 'hasNextPage': false}
        : payload;
    return ApiResponse(statusCode: 200, body: jsonEncode(body));
  }
}

void main() {
  group('Home Dashboard DTO', () {
    test('preserves unavailable trips as null', () {
      final dashboard = HomeDashboardDto.decode(response());
      expect(dashboard.traveler.userId, _id);
      expect(dashboard.traveler.fullName, 'Asha Kumar');
      expect(dashboard.upcomingTrips, isNull);
    });

    test('preserves available but empty trips as empty', () {
      final dashboard = HomeDashboardDto.decode(response(upcomingTrips: []));
      expect(dashboard.upcomingTrips, isEmpty);
      expect(dashboard.upcomingTrips, isNotNull);
    });

    test('maps actual trip dates and names', () {
      final dashboard = HomeDashboardDto.decode(
        response(
          upcomingTrips: [
            {
              'tripId': _tripId,
              'tripName': 'Ella Adventure',
              'startDate': '2026-12-02',
              'endDate': '2026-12-05',
            },
          ],
        ),
      );
      expect(dashboard.upcomingTrips!.single.tripId, _tripId);
      expect(dashboard.upcomingTrips!.single.tripName, 'Ella Adventure');
      expect(
        dashboard.upcomingTrips!.single.startDate,
        DateTime.utc(2026, 12, 2),
      );
    });

    test('rejects unsuccessful response envelope', () {
      expect(
        () => HomeDashboardDto.decode(response(success: false)),
        throwsFormatException,
      );
    });

    test('rejects missing traveler details', () {
      expect(
        () => HomeDashboardDto.decode({
          'success': true,
          'data': {'traveler': null},
        }),
        throwsFormatException,
      );
    });

    test('rejects invalid traveler identifier', () {
      final payload = response();
      (payload['data'] as Map<String, Object?>)['traveler'] = {
        'userId': 'not-a-guid',
        'fullName': 'Asha Kumar',
        'photoUrl': null,
      };
      expect(() => HomeDashboardDto.decode(payload), throwsFormatException);
    });

    test('rejects invalid calendar dates', () {
      final payload = response(
        upcomingTrips: [
          {
            'tripId': _tripId,
            'tripName': 'Bad Date',
            'startDate': '2026-02-30',
            'endDate': '2026-03-04',
          },
        ],
      );
      expect(() => HomeDashboardDto.decode(payload), throwsFormatException);
    });

    test('rejects trip end preceding start', () {
      final payload = response(
        upcomingTrips: [
          {
            'tripId': _tripId,
            'tripName': 'Backwards',
            'startDate': '2026-12-09',
            'endDate': '2026-12-02',
          },
        ],
      );
      expect(() => HomeDashboardDto.decode(payload), throwsFormatException);
    });

    test('rejects invalid upcoming-trips type', () {
      expect(
        () => HomeDashboardDto.decode(response(upcomingTrips: 'not a list')),
        throwsFormatException,
      );
    });

    test('rejects fabricated empty identity', () {
      final payload = response();
      (payload['data'] as Map<String, Object?>)['traveler'] = {
        'userId': _id,
        'fullName': ' ',
        'photoUrl': null,
      };
      expect(() => HomeDashboardDto.decode(payload), throwsFormatException);
    });
  });

  group('Home API Repository', () {
    test(
      'uses approved GET /api/v1/me/home through injected ApiClient',
      () async {
        final transport = _FakeTransport(response());
        final api = ApiClient(
          config: ApiConfig('https://api.example.com'),
          transport: transport,
        );
        final repository = HomeDashboardApiRepository(api);

        final dashboard = await repository.getDashboard();
        expect(dashboard.traveler.fullName, 'Asha Kumar');
                expect(transport.requests.map((r) => r.method), everyElement(ApiMethod.get));
        expect(transport.requests.map((r) => r.uri.path), [
          '/api/v1/me/home',
          '/api/v1/trips',
        ]);
        expect(transport.requests.last.uri.queryParameters,
            {'PageSize': '50', 'Page': '1'});
        expect(transport.requests.every((r) => !r.headers.containsKey('Authorization')), isTrue);
        expect(dashboard.upcomingTrips, isEmpty);
      },
    );

    test(
      'invalid backend payload becomes safe centralized ApiFailure',
      () async {
        final api = ApiClient(
          config: ApiConfig('https://api.example.com'),
          transport: _FakeTransport({'data': null}),
        );
        await expectLater(
          HomeDashboardApiRepository(api).getDashboard(),
          throwsA(
            isA<ApiFailure>().having(
              (e) => e.kind,
              'kind',
              ApiErrorKind.invalidResponse,
            ),
          ),
        );
      },
    );
  });
}
