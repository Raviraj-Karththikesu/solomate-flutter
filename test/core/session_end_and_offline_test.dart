import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/network/offline_banner.dart';
import 'package:solomate_flutter/core/routing/solo_router.dart';

void main() {
  final now = DateTime.utc(2026, 12, 10, 9);

  SessionGrant grant() => SessionGrant(
    identity: const TravelerIdentity(
      userId: '00000000-0000-4000-8000-000000000001',
      fullName: 'Test Traveler',
      email: 'test@example.invalid',
      role: SoloRoles.traveler,
      isEmailVerified: true,
    ),
    accessToken: 'access',
    refreshToken: 'refresh',
    accessTokenExpiresAt: now.add(const Duration(minutes: 15)),
    refreshTokenExpiresAt: now.add(const Duration(days: 7)),
  );

  testWidgets('an ended session goes to sign-in instead of a dead end', (
    tester,
  ) async {
    final session = SessionStore(clock: () => now);
    addTearDown(session.dispose);
    final attempt = session.beginAuthentication();
    session.acceptAuthentication(attempt, grant());
    var ended = 0;

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: SoloRouter(
          session,
          featureBuilders: {SoloRoutes.home: (_) => const Text('Home body')},
          onSessionEnded: (_) => ended++,
        ).onGenerateRoute,
        initialRoute: SoloRoutes.home,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Home body'), findsOneWidget);

    session.clear();
    await tester.pumpAndSettle();

    expect(find.text('Home body'), findsNothing);
    expect(ended, 1);
  });

  group('offline banner', () {
    testWidgets('appears offline and goes away when back online', (
      tester,
    ) async {
      final network = _FakeNetwork(online: false);
      await tester.pumpWidget(
        MaterialApp(
          home: OfflineBanner(
            network: network,
            child: const Scaffold(body: Text('Screen')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('No internet connection. Turn on Wi-Fi or mobile data.'),
        findsOneWidget,
      );
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Screen'), findsOneWidget);

      network.emit(true);
      await tester.pumpAndSettle();
      expect(find.textContaining('No internet'), findsNothing);
      expect(find.text('Screen'), findsOneWidget);
    });

    testWidgets('stays hidden while online', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: OfflineBanner(
            network: _FakeNetwork(online: true),
            child: const Text('Screen'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('No internet'), findsNothing);
    });
  });
}

final class _FakeNetwork implements NetworkStatus {
  _FakeNetwork({required this.online});

  bool online;
  final _changes = StreamController<bool>.broadcast();

  void emit(bool value) {
    online = value;
    _changes.add(value);
  }

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get changes => _changes.stream;
}
