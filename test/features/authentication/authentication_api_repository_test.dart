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

  group('registration and recovery', () {
    final challenge = {
      'challengeId': '00000000-0000-4000-8000-0000000000aa',
      'purpose': 'EMAIL_VERIFICATION',
      'channel': 'EMAIL',
      'destinationMasked': 't***@example.test',
      'expiresAt': '2030-01-01T00:05:00Z',
      'resendAvailableAt': '2030-01-01T00:01:00Z',
    };

    test('register posts the form and returns the challenge', () async {
      final s = setup(200, challenge);

      final result = await s.repository.register(
        fullName: 'Test Traveler',
        email: 'traveler@example.test',
        password: 'Long-Enough-Passphrase-1',
        confirmPassword: 'Long-Enough-Passphrase-1',
      );

      expect(result.isSuccess, isTrue);
      expect(result.value!.challengeId, challenge['challengeId']);
      expect(result.value!.destinationMasked, 't***@example.test');
      expect(
        s.transport.lastRequest!.uri.toString(),
        'https://localhost:7120/api/auth/register',
      );
      expect(jsonDecode(s.transport.lastRequest!.body!), {
        'fullName': 'Test Traveler',
        'email': 'traveler@example.test',
        'password': 'Long-Enough-Passphrase-1',
        'confirmPassword': 'Long-Enough-Passphrase-1',
      });
      expect(s.session.isAuthenticated, isFalse);
    });

    test('verifyEmail sends challengeId and code and accepts 204', () async {
      final s = setup(204, null);

      final result = await s.repository.verifyEmail(
        challengeId: 'abc',
        code: '123456',
      );

      expect(result.isSuccess, isTrue);
      expect(jsonDecode(s.transport.lastRequest!.body!), {
        'challengeId': 'abc',
        'code': '123456',
      });
    });

    test('a rejected code returns a user-facing message', () async {
      final s = setup(400, {'title': 'Invalid authentication request'});

      final result = await s.repository.verifyEmail(
        challengeId: 'abc',
        code: '000000',
      );

      expect(result.isSuccess, isFalse);
      expect(result.message, contains('incorrect or has expired'));
    });

    test('verifyRecoveryOtp returns the reset token', () async {
      final s = setup(200, {
        'resetToken': 't' * 43,
        'expiresAt': '2030-01-01T00:10:00Z',
      });

      final result = await s.repository.verifyRecoveryOtp(
        challengeId: 'abc',
        code: '123456',
      );

      expect(result.value, 't' * 43);
    });

    test('resetPassword maps 401 to an expired session message', () async {
      final s = setup(401, {'title': 'Authentication failed'});

      final result = await s.repository.resetPassword(
        resetToken: 'expired',
        newPassword: 'Long-Enough-Passphrase-1',
        confirmPassword: 'Long-Enough-Passphrase-1',
      );

      expect(result.message, contains('expired'));
    });

    test('forgotPassword maps 503 to temporarily unavailable', () async {
      final s = setup(503, null);

      final result = await s.repository.forgotPassword(
        email: 'traveler@example.test',
      );

      expect(result.message, contains('temporarily unavailable'));
    });

    test('login maps 403 to verification required', () async {
      final s = setup(403, {'title': 'Access denied'});

      final result = await s.repository.login(
        identifier: 'a@b.test',
        password: 'x',
      );

      expect(result.failureReason, LoginFailureReason.verificationRequired);
    });
  });
}
