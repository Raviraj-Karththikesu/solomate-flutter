import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/auth/authenticated_api_transport.dart';
import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';

final class RecordingTransport implements ApiTransport {
  int calls = 0;
  ApiRequest? lastRequest;

  Future<ApiResponse> Function(ApiRequest) handler = (_) async =>
      const ApiResponse(statusCode: 200, body: '{}');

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

  late DateTime now;
  late SessionStore session;
  late RecordingTransport inner;
  late AuthenticatedApiTransport transport;
  late ApiClient client;

  void signIn({String token = 'test-access-token'}) {
    final attempt = session.beginAuthentication();

    final accepted = session.acceptAuthentication(
      attempt,
      SessionGrant(
        identity: const TravelerIdentity(
          userId: '00000000-0000-4000-8000-000000000001',
          fullName: 'Test Traveler',
          email: 'test@example.invalid',
          role: SoloRoles.traveler,
          isEmailVerified: true,
        ),
        accessToken: token,
        refreshToken: 'test-refresh-token',
        accessTokenExpiresAt: now.add(const Duration(minutes: 15)),
        refreshTokenExpiresAt: now.add(const Duration(days: 7)),
      ),
    );

    expect(accepted, isTrue);
  }

  ApiRequest request({Uri? uri, Map<String, String> headers = const {}}) {
    return ApiRequest(
      method: ApiMethod.get,
      uri: uri ?? config.endpoint(['example']),
      headers: headers,
    );
  }

  setUp(() {
    now = DateTime.utc(2026, 11, 24);

    session = SessionStore(clock: () => now);

    inner = RecordingTransport();

    transport = AuthenticatedApiTransport(config, session, inner);

    client = ApiClient(config: config, transport: transport);
  });

  tearDown(() {
    session.dispose();
  });

  test('rejects anonymous requests before sending', () async {
    await expectLater(
      client.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.unauthorized)),
    );

    expect(inner.calls, 0);
  });

  test('attaches the current Bearer token', () async {
    signIn();

    await client.request(ApiMethod.post, ['example'], body: {'value': 1});

    expect(inner.calls, 1);
    expect(
      inner.lastRequest!.headers['Authorization'],
      'Bearer test-access-token',
    );
    expect(inner.lastRequest!.method, ApiMethod.post);
    expect(inner.lastRequest!.body, '{"value":1}');
    expect(inner.lastRequest!.timeout, const Duration(seconds: 30));
  });

  test('rejects untrusted destinations before sending', () async {
    signIn();

    for (final value in [
      'https://example.invalid/api/example',
      'http://localhost:7120/api/example',
      'https://localhost:9999/api/example',
      'https://user@localhost:7120/api/example',
      'https://localhost:7120/hubs/chat',
      'https://localhost:7120/api/a%2Fb',
    ]) {
      await expectLater(
        transport.send(request(uri: Uri.parse(value))),
        throwsA(failure(ApiErrorKind.invalidRequest)),
      );
    }

    expect(inner.calls, 0);
  });

  test('blocks authentication routes in protected transport', () async {
    signIn();

    for (final path in [
      ['auth', 'login'],
      ['AUTH', 'refresh'],
      ['auth', 'logout'],
    ]) {
      await expectLater(
        transport.send(request(uri: config.endpoint(path))),
        throwsA(failure(ApiErrorKind.invalidRequest)),
      );
    }

    expect(inner.calls, 0);
  });

  test('rejects manually supplied authorization headers', () async {
    signIn();

    await expectLater(
      transport.send(
        request(headers: {'authorization': 'Bearer external-token'}),
      ),
      throwsA(failure(ApiErrorKind.invalidRequest)),
    );

    expect(inner.calls, 0);
  });

  test('rejects expired sessions before sending', () async {
    signIn();

    now = now.add(const Duration(minutes: 16));

    await expectLater(
      client.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.unauthorized)),
    );

    expect(inner.calls, 0);
  });

  test('current 401 clears the session without retry', () async {
    signIn();

    inner.handler = (_) async => const ApiResponse(statusCode: 401, body: '');

    await expectLater(
      client.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.unauthorized)),
    );

    expect(session.isAuthenticated, isFalse);
    expect(inner.calls, 1);
  });

  test('403 preserves the session and is not retried', () async {
    signIn();

    inner.handler = (_) async => const ApiResponse(statusCode: 403, body: '');

    await expectLater(
      client.request(ApiMethod.get, ['example']),
      throwsA(failure(ApiErrorKind.forbidden)),
    );

    expect(session.isAuthenticated, isTrue);
    expect(inner.calls, 1);
  });

  test('rejects successful results from cleared sessions', () async {
    signIn();

    final pending = Completer<ApiResponse>();

    inner.handler = (_) => pending.future;

    final result = client.request(ApiMethod.get, ['example']);

    final assertion = expectLater(
      result,
      throwsA(failure(ApiErrorKind.unauthorized)),
    );

    session.clear();

    pending.complete(
      const ApiResponse(statusCode: 200, body: '{"private":true}'),
    );

    await assertion;

    expect(inner.calls, 1);
    expect(session.isAuthenticated, isFalse);
  });

  test('late 401 cannot clear a newer session', () async {
    signIn();

    final pending = Completer<ApiResponse>();

    inner.handler = (_) => pending.future;

    final result = client.request(ApiMethod.get, ['example']);

    final assertion = expectLater(
      result,
      throwsA(failure(ApiErrorKind.unauthorized)),
    );

    signIn(token: 'new-test-token');

    pending.complete(const ApiResponse(statusCode: 401, body: ''));

    await assertion;

    expect(session.isAuthenticated, isTrue);
    expect(session.accessTokenForRequest(), 'new-test-token');
    expect(inner.calls, 1);
  });
}
