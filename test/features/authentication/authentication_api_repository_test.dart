import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/authentication/domain/entities/login_result.dart';
import 'package:solomate_flutter/features/authentication/infrastructure/repositories/authentication_api_repository.dart';

final class _FakeTransport implements ApiTransport {
  _FakeTransport(this.response);

  final ApiResponse response;
  ApiRequest? lastRequest;

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    lastRequest = request;
    return response;
  }
}

Map<String, Object?> _dto({String role = 'TRAVELER', bool verified = true}) {
  final now = DateTime.now().toUtc();
  return {
    'userId': '00000000-0000-4000-8000-000000000001',
    'fullName': 'Test Traveler',
    'email': 'traveler@example.test',
    'role': role,
    'isEmailVerified': verified,
    'accessToken': 'header.payload.signature',
    'refreshToken': 'r' * 43,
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
    AuthenticationApiRepository repository,
    SessionStore session,
    _FakeTransport transport,
  })
  setup(int status, Object? body) {
    final transport = _FakeTransport(
      ApiResponse(
        statusCode: status,
        body: body == null ? '' : jsonEncode(body),
      ),
    );
    final session = SessionStore();
    final repository = AuthenticationApiRepository(
      publicApi: ApiClient(config: config, transport: transport),
      session: session,
    );
    return (repository: repository, session: session, transport: transport);
  }

  test(
    'posts email and password to /api/auth/login and stores the session',
    () async {
      final s = setup(200, _dto());

      final result = await s.repository.login(
        identifier: 'traveler@example.test',
        password: 'secret',
      );

      expect(result.isSuccess, isTrue);
      expect(
        s.transport.lastRequest!.uri.toString(),
        'https://localhost:7120/api/auth/login',
      );
      expect(jsonDecode(s.transport.lastRequest!.body!), {
        'email': 'traveler@example.test',
        'password': 'secret',
      });
      expect(s.session.isAuthenticated, isTrue);
      expect(s.session.identity!.fullName, 'Test Traveler');
    },
  );

  test('maps 401 to invalid credentials without a session', () async {
    final s = setup(401, {'title': 'Authentication failed'});

    final result = await s.repository.login(
      identifier: 'a@b.test',
      password: 'x',
    );

    expect(result.failureReason, LoginFailureReason.invalidCredentials);
    expect(s.session.isAuthenticated, isFalse);
  });

  test('maps 503 to unavailable', () async {
    final s = setup(503, null);

    final result = await s.repository.login(
      identifier: 'a@b.test',
      password: 'x',
    );

    expect(result.failureReason, LoginFailureReason.unavailable);
  });

  test('rejects non-traveler roles', () async {
    final s = setup(200, _dto(role: 'SYSTEM_ADMINISTRATOR'));

    final result = await s.repository.login(
      identifier: 'a@b.test',
      password: 'x',
    );

    expect(result.failureReason, LoginFailureReason.unsupportedRole);
    expect(s.session.isAuthenticated, isFalse);
  });

  test('rejects malformed responses', () async {
    final s = setup(200, {'userId': 'x'});

    final result = await s.repository.login(
      identifier: 'a@b.test',
      password: 'x',
    );

    expect(result.failureReason, LoginFailureReason.unknown);
    expect(s.session.isAuthenticated, isFalse);
  });
}
