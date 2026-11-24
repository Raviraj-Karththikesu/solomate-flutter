import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/session_store.dart';

void main() {
  final initialTime = DateTime.utc(2026, 11, 24, 10);

  late DateTime now;
  late SessionStore store;

  SessionGrant grant({
    String role = SoloRoles.traveler,
    bool verified = true,
    String userId = '00000000-0000-4000-8000-000000000001',
    String accessToken = 'test-access-token',
    String refreshToken = 'test-refresh-token',
    DateTime? accessExpiry,
    DateTime? refreshExpiry,
  }) {
    return SessionGrant(
      identity: TravelerIdentity(
        userId: userId,
        fullName: 'Test Traveler',
        email: 'test@example.invalid',
        role: role,
        isEmailVerified: verified,
      ),
      accessToken: accessToken,
      refreshToken: refreshToken,
      accessTokenExpiresAt:
          accessExpiry ?? now.add(const Duration(minutes: 15)),
      refreshTokenExpiresAt: refreshExpiry ?? now.add(const Duration(days: 7)),
    );
  }

  bool authenticate(SessionGrant value) {
    final attempt = store.beginAuthentication();

    return store.acceptAuthentication(attempt, value);
  }

  setUp(() {
    now = initialTime;

    store = SessionStore(clock: () => now);
  });

  tearDown(() {
    store.dispose();
  });

  test('starts in an anonymous state', () {
    expect(store.isAuthenticated, isFalse);
    expect(store.identity, isNull);
    expect(store.accessTokenForRequest(), isNull);
  });

  test('accepts an eligible Traveler session', () {
    expect(authenticate(grant()), isTrue);

    expect(store.isAuthenticated, isTrue);
    expect(store.identity?.role, SoloRoles.traveler);

    expect(store.accessTokenForRequest(), 'test-access-token');
  });

  test('rejects unsupported roles', () {
    for (final role in [
      SoloRoles.administrator,
      SoloRoles.provider,
      'UNKNOWN',
      'traveler',
    ]) {
      expect(authenticate(grant(role: role)), isFalse);

      expect(store.isAuthenticated, isFalse);
    }
  });

  test('rejects an unverified account', () {
    expect(authenticate(grant(verified: false)), isFalse);

    expect(store.identity, isNull);
    expect(store.accessTokenForRequest(), isNull);
  });

  test('rejects invalid identity and token values', () {
    final invalid = [
      grant(userId: ''),
      grant(userId: 'not-a-guid'),
      grant(userId: '00000000-0000-0000-0000-000000000000'),
      grant(accessToken: ''),
      grant(refreshToken: ''),
      grant(accessToken: 'invalid token'),
      grant(accessToken: 'invalid\nvalue'),
      grant(accessToken: 'same', refreshToken: 'same'),
    ];

    for (final value in invalid) {
      expect(authenticate(value), isFalse);
      expect(store.isAuthenticated, isFalse);
    }
  });

  test('rejects an expired access token', () {
    expect(authenticate(grant(accessExpiry: now)), isFalse);

    expect(store.accessTokenForRequest(), isNull);
  });

  test('rejects an expired refresh token', () {
    expect(authenticate(grant(refreshExpiry: now)), isFalse);

    expect(store.isAuthenticated, isFalse);
  });

  test('clearing a session rejects pending login results', () {
    final attempt = store.beginAuthentication();

    store.clear();

    expect(store.acceptAuthentication(attempt, grant()), isFalse);

    expect(store.identity, isNull);
  });

  test('a newer attempt invalidates an older attempt', () {
    final first = store.beginAuthentication();
    final second = store.beginAuthentication();

    expect(store.acceptAuthentication(first, grant()), isFalse);

    expect(store.acceptAuthentication(second, grant()), isTrue);
  });

  test('a consumed attempt cannot be replayed', () {
    final attempt = store.beginAuthentication();

    expect(store.acceptAuthentication(attempt, grant()), isTrue);

    expect(store.acceptAuthentication(attempt, grant()), isFalse);

    expect(store.isAuthenticated, isTrue);

    store.clear();

    expect(store.isAuthenticated, isFalse);
    expect(store.accessTokenForRequest(), isNull);
  });

  test('expired credentials are never returned', () {
    expect(authenticate(grant()), isTrue);

    now = now.add(const Duration(minutes: 16));

    expect(store.isAuthenticated, isFalse);
    expect(store.identity, isNull);
    expect(store.accessTokenForRequest(), isNull);
  });

  testWidgets('session expiry notifies listeners and clears state', (
    tester,
  ) async {
    var notifications = 0;

    store.addListener(() {
      notifications++;
    });

    try {
      expect(
        authenticate(grant(accessExpiry: now.add(const Duration(seconds: 1)))),
        isTrue,
      );

      expect(notifications, 1);

      now = now.add(const Duration(seconds: 1));

      await tester.pump(const Duration(seconds: 1));

      expect(store.isAuthenticated, isFalse);
      expect(store.identity, isNull);
      expect(store.accessTokenForRequest(), isNull);
      expect(notifications, 2);
    } finally {
      store.clear();
    }
  });
}
