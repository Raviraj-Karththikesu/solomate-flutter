import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/help_me/domain/help_location.dart';
import 'package:solomate_flutter/features/help_me/infrastructure/device_location.dart';
import 'package:solomate_flutter/features/help_me/infrastructure/help_me_api_repository.dart';
import 'package:solomate_flutter/features/help_me/presentation/widgets/help_location_picker.dart';
import 'package:solomate_flutter/features/trip_planning/domain/trip_models.dart';

final class _FakeLocation implements DeviceLocationProvider {
  _FakeLocation(this.result);

  DeviceLocationResult result;
  int calls = 0;

  @override
  Future<DeviceLocationResult> current() async {
    calls++;
    return result;
  }
}

final class _RecordingTransport implements ApiTransport {
  final bodies = <Map<String, Object?>>[];

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    if (request.body != null) {
      bodies.add(jsonDecode(request.body!) as Map<String, Object?>);
    }

    return const ApiResponse(
      statusCode: 201,
      body:
          '{"requestId":"11111111-1111-4111-8111-111111111111","categoryCode":"DIRECTIONS","urgency":"NORMAL","details":"Need directions please.","status":1,"createdAt":"2026-12-01T10:13:13Z","location":{"accessLevel":1,"locationLabel":"Near Kandy city"},"assignment":null,"version":"AAAAAAABY2I="}',
    );
  }
}

void main() {
  group('HelpLocation', () {
    test('a GPS fix keeps its own coordinates, time and accuracy', () {
      final captured = DateTime.utc(2026, 12, 1, 10, 0, 0);
      final location = HelpLocation.fromGps(
        latitude: 7.2931,
        longitude: 80.6395,
        accuracyMeters: 22,
        capturedAt: captured,
      );

      expect(location.isGps, isTrue);
      expect(location.latitude, 7.2931);
      expect(location.longitude, 80.6395);
      expect(location.capturedAt, captured);
      expect(location.label, 'Near Kandy city');
      expect(location.isLowAccuracy, isFalse);
    });

    test('a poor fix is flagged as low accuracy', () {
      final location = HelpLocation.fromGps(
        latitude: 7.29,
        longitude: 80.63,
        accuracyMeters: 900,
        capturedAt: DateTime.now(),
      );

      expect(location.isLowAccuracy, isTrue);
    });

    test('a hand-picked place is not presented as GPS', () {
      final location = HelpLocation.chosen(TripAnchor.all.first);

      expect(location.isGps, isFalse);
      expect(location.accuracyMeters, isNull);
    });
  });

  test('the request body carries the reading, not "now" and not 0,0', () async {
    final transport = _RecordingTransport();
    final api = ApiClient(
      config: ApiConfig('https://localhost:7120'),
      transport: transport,
    );
    final captured = DateTime.utc(2026, 12, 1, 9, 59, 58);

    await HelpMeApiRepository(api).create(
      categoryCode: 'DIRECTIONS',
      urgency: 'NORMAL',
      details: 'Need directions please.',
      location: HelpLocation.fromGps(
        latitude: 7.2931,
        longitude: 80.6395,
        accuracyMeters: 20,
        capturedAt: captured,
      ),
      shareLocation: true,
    );

    final body = transport.bodies.single;
    expect(body['latitude'], 7.2931);
    expect(body['longitude'], 80.6395);
    expect(body['locationCapturedAt'], captured.toIso8601String());
    expect(body['locationLabel'], 'Near Kandy city');
    expect(body['locationSharingConsent'], isTrue);
  });

  group('HelpLocationPicker', () {
    Widget host(
      DeviceLocationProvider provider,
      ValueChanged<HelpLocation> onChanged,
    ) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: HelpLocationPicker(provider: provider, onChanged: onChanged),
        ),
      ),
    );

    testWidgets('reads nothing until the traveler asks', (tester) async {
      final provider = _FakeLocation(
        const DeviceLocationResult.failure(DeviceLocationProblem.unavailable),
      );
      HelpLocation? latest;

      await tester.pumpWidget(host(provider, (v) => latest = v));
      await tester.pump();

      expect(provider.calls, 0);
      expect(latest?.isGps, isFalse);
      expect(find.byKey(const Key('place_dropdown')), findsOneWidget);
    });

    testWidgets('a denied permission is explained and manual choice stays', (
      tester,
    ) async {
      final provider = _FakeLocation(
        const DeviceLocationResult.failure(
          DeviceLocationProblem.permissionDenied,
        ),
      );
      HelpLocation? latest;

      await tester.pumpWidget(host(provider, (v) => latest = v));
      await tester.tap(find.byKey(const Key('use_my_location')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('location_problem')), findsOneWidget);
      expect(find.textContaining('permission was not given'), findsOneWidget);
      expect(find.byKey(const Key('place_dropdown')), findsOneWidget);
      expect(latest?.isGps, isFalse);
    });

    testWidgets('a GPS fix is confirmed with accuracy and reported upward', (
      tester,
    ) async {
      final provider = _FakeLocation(
        DeviceLocationResult.fix(
          latitude: 7.2931,
          longitude: 80.6395,
          accuracyMeters: 18,
          capturedAt: DateTime.now(),
        ),
      );
      HelpLocation? latest;

      await tester.pumpWidget(host(provider, (v) => latest = v));
      await tester.tap(find.byKey(const Key('use_my_location')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(latest?.isGps, isTrue);
      expect(latest?.latitude, 7.2931);
      expect(find.byKey(const Key('gps_summary')), findsOneWidget);
      expect(find.textContaining('accuracy about 18 m'), findsOneWidget);
      expect(find.byKey(const Key('low_accuracy')), findsNothing);
    });

    testWidgets('a poor fix shows a low-accuracy warning', (tester) async {
      final provider = _FakeLocation(
        DeviceLocationResult.fix(
          latitude: 7.2931,
          longitude: 80.6395,
          accuracyMeters: 800,
          capturedAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(host(provider, (_) {}));
      await tester.tap(find.byKey(const Key('use_my_location')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('low_accuracy')), findsOneWidget);
    });
  });
}

