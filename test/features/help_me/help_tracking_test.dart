import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/help_me/domain/help_models.dart';
import 'package:solomate_flutter/features/help_me/infrastructure/help_me_api_repository.dart';
import 'package:solomate_flutter/features/help_me/presentation/widgets/help_tracking.dart';

final class _Server implements ApiTransport {
  Map<String, Object?> tracking = {};
  final calls = <String>[];

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    calls.add('${request.method.name.toUpperCase()} ${request.uri.path}');

    return ApiResponse(statusCode: 200, body: jsonEncode(tracking));
  }
}

HelpMeApiRepository _repo(_Server server) => HelpMeApiRepository(
  ApiClient(config: ApiConfig('https://localhost:7120'), transport: server),
);

const _assignment = HelpAssignment(
  assignmentId: 'a1',
  requestId: 'r1',
  helperName: 'Nimali',
  status: 2,
  version: 'v',
);

Future<void> _show(WidgetTester tester, _Server server) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: HelperTrackingCard(
            repository: _repo(server),
            assignment: _assignment,
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  test('an encoded route decodes to its points', () {
    final points = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');

    expect(points, hasLength(3));
    expect(points.first.latitude, closeTo(38.5, 1e-5));
    expect(points.first.longitude, closeTo(-120.2, 1e-5));
    expect(points.last.latitude, closeTo(43.252, 1e-5));
    expect(decodePolyline(''), isEmpty);
  });

  testWidgets('the requester sees position, distance, minutes, ETA and age', (
    tester,
  ) async {
    final server = _Server()
      ..tracking = {
        'active': true,
        'status': 'OnTheWay',
        'latitude': 6.9271,
        'longitude': 79.8612,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
        'isStale': false,
        'remainingMeters': 1200,
        'remainingSeconds': 300,
        'estimatedArrivalUtc': DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String(),
        'routePolyline': '_p~iF~ps|U_ulLnnqC_mqNvxq`@',
      };

    await _show(tester, server);

    expect(find.byKey(const Key('helper_tracking_card')), findsOneWidget);
    expect(find.text('Distance left: 1.2 km'), findsOneWidget);
    expect(find.text('About 5 min away'), findsOneWidget);
    expect(find.byKey(const Key('tracking_eta')), findsOneWidget);
    expect(find.text('Updated just now'), findsOneWidget);
    expect(find.byKey(const Key('tracking_stale')), findsNothing);
    expect(server.calls.first, 'GET /api/v1/assignments/a1/tracking');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no recent update is shown as stale, not as current', (
    tester,
  ) async {
    final server = _Server()
      ..tracking = {
        'active': true,
        'status': 'OnTheWay',
        'latitude': 6.9271,
        'longitude': 79.8612,
        'updatedAt': DateTime.now()
            .toUtc()
            .subtract(const Duration(minutes: 2))
            .toIso8601String(),
        'isStale': true,
      };

    await _show(tester, server);

    expect(find.byKey(const Key('tracking_stale')), findsOneWidget);
    expect(find.textContaining('offline'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('after arrival tracking has ended and no position is shown', (
    tester,
  ) async {
    final server = _Server()..tracking = {'active': false, 'status': 'Arrived'};

    await _show(tester, server);

    expect(find.text('Live tracking has ended.'), findsOneWidget);
    expect(find.byKey(const Key('helper_tracking_card')), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
