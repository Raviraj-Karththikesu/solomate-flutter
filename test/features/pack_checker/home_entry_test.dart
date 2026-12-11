import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/auth/solo_session_scope.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/features/home/application/destination_catalog.dart';
import 'package:solomate_flutter/features/home/application/saved_places_store.dart';
import 'package:solomate_flutter/features/home/application/use_cases/get_home_dashboard.dart';
import 'package:solomate_flutter/features/home/infrastructure/repositories/home_dashboard_api_repository.dart';
import 'package:solomate_flutter/features/home/presentation/view_models/home_dashboard_view_model.dart';
import 'package:solomate_flutter/features/home/presentation/views/home_screen.dart';
import 'package:solomate_flutter/features/pack_checker/pack_checker_screen.dart';
import 'package:solomate_flutter/features/profile_settings/infrastructure/repositories/profile_collections_api_repository.dart';
import 'package:solomate_flutter/features/trip_planning/infrastructure/trip_planning_api_repository.dart';

void main() {
  testWidgets(
    'Home keeps its section order and opens the traveler’s packing list',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(480, 900);
      addTearDown(tester.view.reset);
      final session = SessionStore();
      final now = DateTime.now().toUtc();
      session.acceptAuthentication(
        session.beginAuthentication(),
        SessionGrant(
          identity: const TravelerIdentity(
            userId: '00000000-0000-4000-8000-000000000123',
            fullName: 'Test Traveler',
            email: 'test@example.invalid',
            role: SoloRoles.traveler,
            isEmailVerified: true,
          ),
          accessToken: 'test-token',
          refreshToken: 'test-refresh',
          accessTokenExpiresAt: now.add(const Duration(hours: 1)),
          refreshTokenExpiresAt: now.add(const Duration(days: 2)),
        ),
      );
      final api = ApiClient(),
          model = HomeDashboardViewModel(
            GetHomeDashboard(HomeDashboardApiRepository(api)),
          ),
          saved = SavedPlacesStore(ProfileCollectionsApiRepository(api));
      var menuOpens = 0;
      await tester.pumpWidget(
        SoloSessionScope(
          session: session,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(
              body: HomeScreen(
                viewModel: model,
                catalog: DestinationCatalog(TripPlanningApiRepository(api)),
                saved: saved,
                unreadNotifications: 0,
                onOpenMenu: () => menuOpens++,
                onOpenProfile: () {},
                onOpenNotifications: () {},
                onOpenExplore: () {},
                onOpenDistrict: (_) {},
                onOpenDestination: (_) {},
                onOpenTripPlanning: () {},
                onOpenConnectMe: () {},
                onOpenHelpMe: () {},
                onOpenTrip: (_) {},
                onPlanTrip: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_menu')));
      expect(menuOpens, 1);
      expect(tester.takeException(), isNull);
      final card = find.byKey(const Key('home_pack_checker'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Upcoming Trip')).dy,
        lessThan(tester.getTopLeft(find.text('Popular Destinations')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Popular Destinations')).dy,
        lessThan(tester.getTopLeft(card).dy),
      );
      await tester.tap(card);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PackCheckerScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      await tester.tap(card);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PackCheckerScreen), findsOneWidget);
      session.clear();
      await tester.pumpAndSettle();
      expect(find.byType(PackCheckerScreen), findsNothing);
      expect(find.text('Sign in to open your packing list.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      model.dispose();
      saved.dispose();
      session.dispose();
    },
  );
}
