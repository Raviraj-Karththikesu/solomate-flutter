import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/app/solo_app.dart';
import 'package:solomate_flutter/app/solo_services_scope.dart';
import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/solo_session_scope.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/core/realtime/realtime_connection.dart';
import 'package:solomate_flutter/shared/services/solo_services.dart';

final class TestServiceTransport implements ApiTransport {
  int calls = 0;
  ApiRequest? lastRequest;

  Future<ApiResponse> Function(ApiRequest) handler = (_) async =>
      const ApiResponse(statusCode: 200, body: '{"value":1}');

  @override
  Future<ApiResponse> send(ApiRequest request) {
    calls++;
    lastRequest = request;

    return handler(request);
  }
}

Matcher failure(ApiErrorKind kind) =>
    isA<ApiFailure>().having((error) => error.kind, 'kind', kind);

void main() {
  final config = ApiConfig('https://localhost:7120');

  test('default service composition fails closed', () async {
    final services = SoloServices.disabled();

    addTearDown(services.dispose);

    expect(services.session.isAuthenticated, isFalse);

    await expectLater(
      services.publicApi.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.unavailable)),
    );

    await expectLater(
      services.protectedApi.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.unavailable)),
    );

    expect(services.realtime.state, RealtimeConnectionState.unavailable);

    await expectLater(
      services.realtime.connect(),
      throwsA(failure(ApiErrorKind.unavailable)),
    );
  });

  test('public client does not attach Bearer credentials', () async {
    final transport = TestServiceTransport();

    final services = SoloServices.forTesting(config, transport);

    addTearDown(services.dispose);

    expect(await services.publicApi.request(ApiMethod.get, ['example']), {
      'value': 1,
    });

    expect(transport.calls, 1);

    expect(transport.lastRequest!.headers['Authorization'], isNull);
  });

  test('protected client blocks anonymous requests', () async {
    final transport = TestServiceTransport();

    final services = SoloServices.forTesting(config, transport);

    addTearDown(services.dispose);

    await expectLater(
      services.protectedApi.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.unauthorized)),
    );

    expect(transport.calls, 0);
  });

  test('protected API uses the application session instance', () async {
    final transport = TestServiceTransport();

    final services = SoloServices.forTesting(config, transport);

    addTearDown(services.dispose);

    final now = DateTime.now().toUtc();

    final attempt = services.session.beginAuthentication();

    expect(
      services.session.acceptAuthentication(
        attempt,
        SessionGrant(
          identity: const TravelerIdentity(
            userId: '00000000-0000-4000-8000-000000000001',
            fullName: 'Test Traveler',
            email: 'test@example.invalid',
            role: SoloRoles.traveler,
            isEmailVerified: true,
          ),
          accessToken: 'test-access-token',
          refreshToken: 'test-refresh-token',
          accessTokenExpiresAt: now.add(const Duration(minutes: 15)),
          refreshTokenExpiresAt: now.add(const Duration(days: 7)),
        ),
      ),
      isTrue,
    );

    await services.protectedApi.request(ApiMethod.get, ['example']);

    expect(
      transport.lastRequest!.headers['Authorization'],
      'Bearer test-access-token',
    );

    await services.publicApi.request(ApiMethod.get, ['example']);

    expect(transport.lastRequest!.headers['Authorization'], isNull);

    services.session.clear();

    await expectLater(
      services.protectedApi.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.unauthorized)),
    );

    expect(transport.calls, 2);
  });

  test('disposed services reject retained client requests', () async {
    final transport = TestServiceTransport();

    final services = SoloServices.forTesting(config, transport);

    final publicApi = services.publicApi;

    services.dispose();
    services.dispose();

    await expectLater(
      publicApi.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.unavailable)),
    );

    expect(transport.calls, 0);
    expect(services.session.isAuthenticated, isFalse);
  });

  test('disposal rejects a pending public API response', () async {
    final pending = Completer<ApiResponse>();
    final transport = TestServiceTransport();

    transport.handler = (_) => pending.future;

    final services = SoloServices.forTesting(config, transport);

    addTearDown(services.dispose);

    final result = services.publicApi.request(ApiMethod.get, ['example']);

    final assertion = expectLater(
      result,
      throwsA(failure(ApiErrorKind.unavailable)),
    );

    services.dispose();

    pending.complete(const ApiResponse(statusCode: 200, body: '{"value":1}'));

    await assertion;

    expect(transport.calls, 1);
  });

  testWidgets('root shares one service and session instance', (tester) async {
    await tester.pumpWidget(const SoloApp());

    final serviceScope = tester.widget<SoloServicesScope>(
      find.byType(SoloServicesScope),
    );

    final sessionScope = tester.widget<SoloSessionScope>(
      find.byType(SoloSessionScope),
    );

    final services = serviceScope.services;

    expect(identical(services.session, sessionScope.notifier), isTrue);

    expect(services.session.isAuthenticated, isFalse);

    expect(find.text('Getting SoloMate ready...'), findsOneWidget);

    await tester.pumpWidget(const SoloApp());

    final rebuiltScope = tester.widget<SoloServicesScope>(
      find.byType(SoloServicesScope),
    );

    expect(identical(rebuiltScope.services, services), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());

    expect(() => services.session.beginAuthentication(), throwsStateError);
  });
}
