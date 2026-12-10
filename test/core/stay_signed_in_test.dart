import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/auth/session_vault.dart';
import 'package:solomate_flutter/features/onboarding/presentation/permissions_screen.dart';

void main() {
  late DateTime now;
  late SessionStore store;

  SessionGrant grant({
    String refresh = 'refresh-1',
    String access = 'access-1',
    Duration accessLife = const Duration(minutes: 15),
    Duration refreshLife = const Duration(days: 7),
  }) => SessionGrant(
    identity: const TravelerIdentity(
      userId: '00000000-0000-4000-8000-000000000001',
      fullName: 'Test Traveler',
      email: 'test@example.invalid',
      role: SoloRoles.traveler,
      isEmailVerified: true,
    ),
    accessToken: access,
    refreshToken: refresh,
    accessTokenExpiresAt: now.add(accessLife),
    refreshTokenExpiresAt: now.add(refreshLife),
  );

  setUp(() {
    now = DateTime.utc(2026, 12, 10, 8);
    store = SessionStore(clock: () => now, keepWhileRenewable: true);
  });

  tearDown(() => store.dispose());

  group('vault format', () {
    test('round-trips a grant', () {
      final original = grant();
      final copy = SessionGrant.fromVaultJson(original.toVaultJson())!;
      expect(copy.refreshToken, original.refreshToken);
      expect(copy.identity.email, original.identity.email);
      expect(copy.refreshTokenExpiresAt, original.refreshTokenExpiresAt);
      expect(copy.refreshTokenExpiresAt.isUtc, isTrue);
    });

    test('rejects malformed data', () {
      expect(SessionGrant.fromVaultJson('nope'), isNull);
      expect(
        SessionGrant.fromVaultJson({...grant().toVaultJson(), 'role': 1}),
        isNull,
      );
    });
  });

  group('renewable session', () {
    test('stays signed in after the access token expires', () {
      final attempt = store.beginAuthentication();
      expect(store.acceptAuthentication(attempt, grant()), isTrue);

      now = now.add(const Duration(hours: 3));

      expect(store.isAuthenticated, isTrue);
      expect(store.accessTokenForRequest(), isNull);
      expect(store.refreshTokenForRotation(), 'refresh-1');
    });

    test('ends when the refresh token expires', () {
      final attempt = store.beginAuthentication();
      store.acceptAuthentication(attempt, grant());

      now = now.add(const Duration(days: 8));

      expect(store.isAuthenticated, isFalse);
      expect(store.refreshTokenForRotation(), isNull);
    });

    test('restores a saved session even with an expired access token', () {
      final saved = grant(accessLife: const Duration(minutes: 15));
      now = now.add(const Duration(days: 2));

      expect(store.restore(saved), isTrue);
      expect(store.isAuthenticated, isTrue);
      expect(store.identity?.fullName, 'Test Traveler');
    });

    test('does not restore an expired session', () {
      final saved = grant();
      now = now.add(const Duration(days: 8));
      expect(store.restore(saved), isFalse);
    });

    test('strict stores never restore', () {
      final strict = SessionStore(clock: () => now);
      expect(strict.restore(grant()), isFalse);
      strict.dispose();
    });

    test('renews once for concurrent requests', () async {
      store.restore(grant(accessLife: Duration.zero));
      var renewals = 0;
      store.renew = () async {
        renewals++;
        await Future<void>.delayed(Duration.zero);
        return store.rotateAuthentication(
          grant(refresh: 'refresh-2', access: 'access-2'),
        );
      };

      final tokens = await Future.wait([
        store.freshAccessToken(),
        store.freshAccessToken(),
      ]);

      expect(renewals, 1);
      expect(tokens, ['access-2', 'access-2']);
    });

    test('does not renew a token that is still fresh', () async {
      final attempt = store.beginAuthentication();
      store.acceptAuthentication(attempt, grant());
      var renewals = 0;
      store.renew = () async {
        renewals++;
        return true;
      };

      expect(await store.freshAccessToken(), 'access-1');
      expect(renewals, 0);
    });
  });

  group('vault sync', () {
    test('saves on sign-in and renewal, deletes on sign-out', () async {
      final vault = MemorySessionVault();
      final sync = SessionVaultSync(store, vault);

      final attempt = store.beginAuthentication();
      store.acceptAuthentication(attempt, grant());
      await sync.settled;
      expect(vault.session?.refreshToken, 'refresh-1');

      store.rotateAuthentication(grant(refresh: 'refresh-2', access: 'a2'));
      await sync.settled;
      expect(vault.session?.refreshToken, 'refresh-2');

      store.clear();
      await sync.settled;
      expect(vault.session, isNull);
      sync.dispose();
    });
  });

  group('permissions screen', () {
    testWidgets('asks for location and continues', (tester) async {
      final location = _FakeLocation(LocationAccessStatus.notAsked);
      var done = false;
      await tester.pumpWidget(
        MaterialApp(
          home: PermissionsScreen(
            location: location,
            onDone: () => done = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Allow'), findsOneWidget);
      expect(find.text('Continue without location'), findsOneWidget);

      location.next = LocationAccessStatus.allowed;
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();

      expect(location.requests, 1);
      expect(find.text('Allowed'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      expect(done, isTrue);
    });

    testWidgets('sends a blocked permission to Settings', (tester) async {
      final location = _FakeLocation(LocationAccessStatus.blocked);
      await tester.pumpWidget(
        MaterialApp(
          home: PermissionsScreen(location: location, onDone: () {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();
      expect(location.settingsOpened, 1);
      expect(location.requests, 0);
    });
  });
}

final class _FakeLocation implements LocationAccess {
  _FakeLocation(this.current);

  LocationAccessStatus current;
  LocationAccessStatus? next;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<LocationAccessStatus> status() async => current;

  @override
  Future<LocationAccessStatus> request() async {
    requests++;
    current = next ?? LocationAccessStatus.denied;
    return current;
  }

  @override
  Future<void> openAppSettings() async => settingsOpened++;

  @override
  Future<void> openLocationSettings() async {}
}
