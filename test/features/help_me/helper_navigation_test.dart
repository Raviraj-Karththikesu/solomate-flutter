import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/help_me/domain/help_models.dart';
import 'package:solomate_flutter/features/help_me/infrastructure/help_me_api_repository.dart';
import 'package:solomate_flutter/features/help_me/presentation/views/helper_navigation_screen.dart';
import 'package:solomate_flutter/features/help_me/presentation/widgets/help_tracking.dart';

final class _Server implements ApiTransport {
  int destinationStatus = 200;
  int assignmentStatus = 2;
  final calls = <String>[];

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final path = request.uri.path;
    calls.add('${request.method.name.toUpperCase()} $path');
    if (path.endsWith('/destination')) {
      return ApiResponse(
        statusCode: destinationStatus,
        body: destinationStatus == 200
            ? jsonEncode({
                'assignmentId': 'a1',
                'latitude': 7.2906,
                'longitude': 80.6337,
                'locationLabel': 'Kandy town',
              })
            : '{"code":"INVALID_STATE"}',
      );
    }

    return ApiResponse(
      statusCode: 200,
      body: jsonEncode({
        'assignmentId': 'a1',
        'requestId': 'r1',
        'helperDisplayName': 'Nimali',
        'status': assignmentStatus,
        'version': 'v',
      }),
    );
  }
}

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
      home: HelperNavigationScreen(
        repository: HelpMeApiRepository(
          ApiClient(config: ApiConfig('https://localhost:7120'), transport: server),
        ),
        assignment: _assignment,
        useNavigationSdk: false,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  test('a route survives encoding and decoding', () {
    final points = [
      const LatLng(7.2906, 80.6337),
      const LatLng(7.2951, 80.6359),
      const LatLng(7.3010, 80.6412),
    ];

    final decoded = decodePolyline(encodePolyline(points));

    expect(decoded, hasLength(3));
    for (var i = 0; i < 3; i++) {
      expect(decoded[i].latitude, closeTo(points[i].latitude, 1e-5));
      expect(decoded[i].longitude, closeTo(points[i].longitude, 1e-5));
    }
    expect(encodePolyline([const LatLng(38.5, -120.2)]), '_p~iF~ps|U');
  });

  test('Google Maps directions point at the traveler', () {
    final uri = googleMapsDirections(
      const HelpDestination(latitude: 7.2906, longitude: 80.6337),
    );

    expect(uri.host, 'www.google.com');
    expect(uri.queryParameters['destination'], '7.2906,80.6337');
    expect(uri.queryParameters['travelmode'], 'driving');
  });

  test('refusals are explained plainly', () {
    expect(
      explainDestinationFailure(ApiFailure.fromStatus(409)),
      contains('no longer on the way'),
    );
    expect(
      explainDestinationFailure(ApiFailure.fromStatus(404)),
      contains('not shared an exact location'),
    );
  });

  testWidgets('without the SDK the helper gets Google Maps directions', (
    tester,
  ) async {
    final server = _Server();
    await _show(tester, server);

    expect(server.calls, contains('GET /api/v1/assignments/a1/destination'));
    expect(find.text('Kandy town'), findsOneWidget);
    expect(find.byKey(const Key('helper_nav_open_maps')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('after arrival or cancellation there is nothing to navigate to', (
    tester,
  ) async {
    final server = _Server()..destinationStatus = 409;
    await _show(tester, server);

    expect(find.textContaining('Navigation has ended'), findsOneWidget);
    expect(find.byKey(const Key('helper_nav_open_maps')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a cancelled assignment stops navigation', (tester) async {
    final server = _Server();
    await _show(tester, server);

    server.assignmentStatus = 5;
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('cancelled this request'), findsOneWidget);
    expect(find.byKey(const Key('helper_nav_open_maps')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
