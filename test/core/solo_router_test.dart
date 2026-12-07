import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/app/solo_app.dart';
import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/auth/solo_session_scope.dart';
import 'package:solomate_flutter/core/routing/solo_router.dart';

void main() {
  final start = DateTime.utc(2026, 11, 24);

  void signIn(
    SessionStore session, {
    String token = 'test-access-token',
    Duration lifetime = const Duration(minutes: 15),
  }) {
    final attempt = session.beginAuthentication();

    expect(
      session.acceptAuthentication(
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
          accessTokenExpiresAt: start.add(lifetime),
          refreshTokenExpiresAt: start.add(const Duration(days: 7)),
        ),
      ),
      isTrue,
    );
  }

  Future<void> open(WidgetTester tester, String path) async {
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    unawaited(navigator.pushNamed<void>(path));

    await tester.pumpAndSettle();
  }

  Future<void> withRouter(
    WidgetTester tester,
    Future<void> Function(SessionStore) run, {
    DateTime Function()? clock,
  }) async {
    final session = SessionStore(clock: clock ?? () => start);

    final router = SoloRouter(
      session,
      featureBuilders: {
        SoloRoutes.home: (_) =>
            const Scaffold(body: Text('Protected test content')),
      },
    );

    try {
      await tester.pumpWidget(
        MaterialApp(
          home: const Scaffold(body: Text('Test root')),
          onGenerateRoute: router.onGenerateRoute,
        ),
      );

      await run(session);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
    }
  }

  testWidgets('root provides one anonymous session scope', (tester) async {
    await tester.pumpWidget(const SoloApp());

    final scope = tester.widget<SoloSessionScope>(
      find.byType(SoloSessionScope),
    );

    expect(scope.notifier, isNotNull);
    expect(scope.notifier!.isAuthenticated, isFalse);
    expect(find.text('Getting SoloMate ready...'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('public login route is accessible', (tester) async {
    await withRouter(tester, (session) async {
      await open(tester, SoloRoutes.login);

      expect(find.text('Sign-in is not available yet.'), findsOneWidget);

      expect(session.isAuthenticated, isFalse);
    });
  });

  testWidgets('unknown routes fail safely', (tester) async {
    await withRouter(tester, (session) async {
      await open(tester, '/unknown-route');

      expect(find.text('Page not found'), findsOneWidget);
      expect(find.text('Protected test content'), findsNothing);
    });
  });

  testWidgets('all protected routes reject anonymous access', (tester) async {
    await withRouter(tester, (session) async {
      expect(SoloRoutes.protectedRoutes.length, 7);

      for (final path in SoloRoutes.protectedRoutes.keys) {
        await open(tester, path);

        expect(find.text('Sign-in required'), findsOneWidget);

        expect(find.text('Protected test content'), findsNothing);

        tester.state<NavigatorState>(find.byType(Navigator)).pop();

        await tester.pumpAndSettle();
      }
    });
  });

  testWidgets('eligible session can access a registered feature', (
    tester,
  ) async {
    await withRouter(tester, (session) async {
      signIn(session);

      await open(tester, SoloRoutes.home);

      expect(find.text('Protected test content'), findsOneWidget);

      expect(find.text('Sign-in required'), findsNothing);
    });
  });

  testWidgets('logout removes mounted protected content', (tester) async {
    await withRouter(tester, (session) async {
      signIn(session);

      await open(tester, SoloRoutes.home);

      expect(find.text('Protected test content'), findsOneWidget);

      session.clear();

      await tester.pumpAndSettle();

      expect(find.text('Protected test content'), findsNothing);

      expect(find.text('Sign-in required'), findsOneWidget);
    });
  });

  testWidgets('session replacement invalidates an old route', (tester) async {
    await withRouter(tester, (session) async {
      signIn(session);

      await open(tester, SoloRoutes.home);

      signIn(session, token: 'replacement-token');

      await tester.pumpAndSettle();

      expect(session.isAuthenticated, isTrue);

      expect(find.text('Protected test content'), findsNothing);

      expect(find.text('Sign-in required'), findsOneWidget);
    });
  });

  testWidgets('session expiry removes protected content', (tester) async {
    var now = start;

    await withRouter(tester, (session) async {
      signIn(session, lifetime: const Duration(seconds: 5));

      await open(tester, SoloRoutes.home);

      expect(find.text('Protected test content'), findsOneWidget);

      now = start.add(const Duration(seconds: 5));

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(session.isAuthenticated, isFalse);

      expect(find.text('Protected test content'), findsNothing);

      expect(find.text('Sign-in required'), findsOneWidget);
    }, clock: () => now);
  });

  testWidgets('previously denied route does not auto-unlock', (tester) async {
    await withRouter(tester, (session) async {
      await open(tester, SoloRoutes.home);

      signIn(session);

      await tester.pumpAndSettle();

      expect(session.isAuthenticated, isTrue);
      expect(find.text('Sign-in required'), findsOneWidget);
      expect(find.text('Protected test content'), findsNothing);
    });
  });
}
