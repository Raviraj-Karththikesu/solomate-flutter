import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/authentication/application/session_keep_alive.dart';
import 'package:solomate_flutter/features/authentication/infrastructure/repositories/authentication_api_repository.dart';
import 'package:solomate_flutter/features/authentication/presentation/views/otp_screen.dart';

final class _ScriptedTransport implements ApiTransport {
  final List<ApiRequest> requests = [];
  final List<ApiResponse> responses = [];
  Duration delay = Duration.zero;

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return responses.removeAt(0);
  }
}

const _userId = '00000000-0000-4000-8000-000000000001';

SessionGrant _grant(
  String refresh, {
  Duration access = const Duration(minutes: 15),
}) {
  final now = DateTime.now().toUtc();
  return SessionGrant(
    identity: const TravelerIdentity(
      userId: _userId,
      fullName: 'Test Traveler',
      email: 'traveler@example.test',
      role: SoloRoles.traveler,
      isEmailVerified: true,
    ),
    accessToken: 'access.$refresh.sig',
    refreshToken: refresh,
    accessTokenExpiresAt: now.add(access),
    refreshTokenExpiresAt: now.add(const Duration(days: 7)),
  );
}

Map<String, Object?> _dto(String refresh) {
  final now = DateTime.now().toUtc();
  return {
    'userId': _userId,
    'fullName': 'Test Traveler',
    'email': 'traveler@example.test',
    'role': 'TRAVELER',
    'isEmailVerified': true,
    'accessToken': 'access.$refresh.sig',
    'refreshToken': refresh,
    'tokenType': 'Bearer',
    'accessTokenExpiresAt': now
        .add(const Duration(minutes: 15))
        .toIso8601String(),
    'refreshTokenExpiresAt': now.add(const Duration(days: 7)).toIso8601String(),
  };
}

void main() {
  final config = ApiConfig('https://localhost:7120');

  ({
    SessionStore session,
    _ScriptedTransport transport,
    AuthenticationApiRepository repo,
  })
  setup() {
    final session = SessionStore();
    final transport = _ScriptedTransport();
    final repo = AuthenticationApiRepository(
      publicApi: ApiClient(config: config, transport: transport),
      session: session,
    );
    session.acceptAuthentication(
      session.beginAuthentication(),
      _grant('r' * 43),
    );
    return (session: session, transport: transport, repo: repo);
  }

  group('SessionStore.rotateAuthentication', () {
    test('keeps the generation and swaps tokens', () {
      final s = setup();
      final generation = s.session.generation;

      expect(s.session.rotateAuthentication(_grant('n' * 43)), isTrue);
      expect(s.session.generation, generation);
      expect(s.session.refreshTokenForRotation(), 'n' * 43);
    });

    test('rejects a grant for another user or a reused refresh token', () {
      final s = setup();
      expect(s.session.rotateAuthentication(_grant('r' * 43)), isFalse);
    });
  });

  test('refreshes asked for at the same time share one request', () async {
    final s = setup();
    s.transport.responses.add(
      ApiResponse(statusCode: 200, body: jsonEncode(_dto('n' * 43))),
    );

    expect(
      await Future.wait([s.repo.refreshSession(), s.repo.refreshSession()]),
      [true, true],
    );
    expect(s.transport.requests, hasLength(1));
    expect(s.session.isAuthenticated, isTrue);
    expect(s.session.refreshTokenForRotation(), 'n' * 43);

    // The next one is a new request with the new token.
    s.transport.responses.add(
      ApiResponse(statusCode: 200, body: jsonEncode(_dto('m' * 43))),
    );
    expect(await s.repo.refreshSession(), isTrue);
    expect(s.transport.requests.last.body, contains('n' * 43));
  });

  testWidgets('reopening with an expired access token refreshes only once', (
    tester,
  ) async {
    final session = SessionStore(keepWhileRenewable: true);
    final transport = _ScriptedTransport()
      ..delay = const Duration(milliseconds: 300);
    transport.responses.add(
      ApiResponse(statusCode: 200, body: jsonEncode(_dto('n' * 43))),
    );
    final repo = AuthenticationApiRepository(
      publicApi: ApiClient(config: config, transport: transport),
      session: session,
    );
    session.renew = repo.refreshSession;
    final keepAlive = SessionKeepAlive(session: session, repository: repo);
    session.restore(
      _grant('r' * 43, access: const Duration(minutes: -5)),
    );
    final token = session.freshAccessToken();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(await token, isNotNull);
    expect(transport.requests, hasLength(1));
    expect(session.isAuthenticated, isTrue);
    keepAlive.dispose();
    session.dispose();
  });

  test(
    'refreshSession rotates the session from POST /api/auth/refresh',
    () async {
      final s = setup();
      s.transport.responses.add(
        ApiResponse(statusCode: 200, body: jsonEncode(_dto('n' * 43))),
      );

      expect(await s.repo.refreshSession(), isTrue);
      expect(s.transport.requests.single.uri.path, '/api/auth/refresh');
      expect(jsonDecode(s.transport.requests.single.body!), {
        'refreshToken': 'r' * 43,
      });
      expect(s.session.refreshTokenForRotation(), 'n' * 43);
    },
  );

  test('a rejected refresh ends the session', () async {
    final s = setup();
    s.transport.responses.add(const ApiResponse(statusCode: 401, body: ''));

    expect(await s.repo.refreshSession(), isFalse);
    expect(s.session.isAuthenticated, isFalse);
  });

  test('a transient refresh failure keeps the session', () async {
    final s = setup();
    s.transport.responses.add(const ApiResponse(statusCode: 503, body: ''));

    expect(await s.repo.refreshSession(), isFalse);
    expect(s.session.isAuthenticated, isTrue);
  });

  test('logout clears locally and revokes with the bearer token', () async {
    final s = setup();
    s.transport.responses.add(const ApiResponse(statusCode: 204, body: ''));

    await s.repo.logout();

    expect(s.session.isAuthenticated, isFalse);
    final request = s.transport.requests.single;
    expect(request.uri.path, '/api/auth/logout');
    expect(request.headers['Authorization'], 'Bearer access.${'r' * 43}.sig');
    expect(jsonDecode(request.body!), {'refreshToken': 'r' * 43});
  });

  test('resendVerification posts the email', () async {
    final s = setup();
    s.transport.responses.add(
      ApiResponse(
        statusCode: 200,
        body: jsonEncode({
          'challengeId': 'abc',
          'destinationMasked': 't***@example.test',
          'expiresAt': '2030-01-01T00:05:00Z',
          'resendAvailableAt': '2030-01-01T00:01:00Z',
        }),
      ),
    );

    final result = await s.repo.resendVerification(
      email: 'traveler@example.test',
    );

    expect(result.value!.challengeId, 'abc');
    expect(
      s.transport.requests.single.uri.path,
      '/api/auth/resend-verification',
    );
  });

  test('ApiClient refuses a bearer token outside /api/auth', () async {
    final transport = _ScriptedTransport();
    final client = ApiClient(config: config, transport: transport);

    expect(
      () => client.request(ApiMethod.get, const ['v1', 'me'], bearerToken: 'x'),
      throwsA(anything),
    );
    expect(transport.requests, isEmpty);
  });

  testWidgets('SessionKeepAlive refreshes one minute before access expiry', (
    tester,
  ) async {
    final session = SessionStore();
    final transport = _ScriptedTransport()
      ..responses.add(
        ApiResponse(statusCode: 200, body: jsonEncode(_dto('n' * 43))),
      );
    final repo = AuthenticationApiRepository(
      publicApi: ApiClient(config: config, transport: transport),
      session: session,
    );
    session.acceptAuthentication(
      session.beginAuthentication(),
      _grant('r' * 43, access: const Duration(minutes: 2)),
    );
    final keepAlive = SessionKeepAlive(session: session, repository: repo);

    await tester.pump(const Duration(seconds: 50));
    expect(transport.requests, isEmpty);

    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(transport.requests.single.uri.path, '/api/auth/refresh');
    expect(session.refreshTokenForRotation(), 'n' * 43);

    keepAlive.dispose();
    session.dispose();
  });

  testWidgets('Resend OTP counts down until the server allows it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var resent = 0;
    final availableAt = DateTime.now().toUtc().add(const Duration(seconds: 3));

    await tester.pumpWidget(
      MaterialApp(
        home: OtpScreen(
          onVerify: (_) async => null,
          resendAvailableAt: () => availableAt,
          onResend: () async {
            resent++;
            return null;
          },
        ),
      ),
    );

    expect(find.textContaining('Resend OTP in'), findsOneWidget);
    await tester.tap(find.byKey(const Key('otp_resend')));
    await tester.pump();
    expect(resent, 0);

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 4)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Resend OTP'), findsOneWidget);
  });
}
