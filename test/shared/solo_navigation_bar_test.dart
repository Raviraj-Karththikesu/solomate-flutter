import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/routing/solo_router.dart';
import 'package:solomate_flutter/core/theme/solo_theme.dart';
import 'package:solomate_flutter/shared/widgets/solo_navigation_bar.dart';

void main() {
  const allRoutes = {
    SoloRoutes.home,
    SoloRoutes.tripPlanning,
    SoloRoutes.connectMe,
    SoloRoutes.helpMe,
    SoloRoutes.profileSettings,
  };

  Widget host({
    String selectedRoute = SoloRoutes.home,
    Set<String> availableRoutes = allRoutes,
    ValueChanged<String>? onNavigate,
  }) {
    return MaterialApp(
      theme: SoloTheme.light,
      home: Scaffold(
        body: const SizedBox.expand(),
        bottomNavigationBar: SoloNavigationBar(
          selectedRoute: selectedRoute,
          availableRoutes: availableRoutes,
          onNavigate: onNavigate ?? (_) {},
        ),
      ),
    );
  }

  NavigationBar navigation(WidgetTester tester) {
    return tester.widget<NavigationBar>(find.byType(NavigationBar));
  }

  List<String> labels(WidgetTester tester) {
    return navigation(tester).destinations
        .cast<NavigationDestination>()
        .map((item) => item.label)
        .toList();
  }

  testWidgets('renders five destinations in common order', (tester) async {
    await tester.pumpWidget(host());

    expect(labels(tester), [
      'Home',
      'Trips',
      'Connect Me',
      'HelpMe',
      'Profile',
    ]);

    expect(navigation(tester).selectedIndex, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('displays only available registered destinations', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        availableRoutes: const {
          SoloRoutes.home,
          SoloRoutes.profileSettings,
          SoloRoutes.notifications,
          '/unsupported',
        },
      ),
    );

    expect(labels(tester), ['Home', 'Profile']);
  });

  testWidgets('hides navigation when fewer than two routes exist', (
    tester,
  ) async {
    for (final routes in [
      <String>{},
      {SoloRoutes.home},
    ]) {
      await tester.pumpWidget(host(availableRoutes: routes));

      expect(find.byType(NavigationBar), findsNothing);
    }
  });

  testWidgets('hides navigation for an unavailable selection', (tester) async {
    await tester.pumpWidget(
      host(
        selectedRoute: SoloRoutes.connectMe,
        availableRoutes: const {SoloRoutes.home, SoloRoutes.profileSettings},
      ),
    );

    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('reports the correct selected destination', (tester) async {
    final requests = <String>[];

    await tester.pumpWidget(host(onNavigate: requests.add));

    await tester.tap(find.byIcon(Icons.map_outlined));

    await tester.pumpAndSettle();

    expect(requests, [SoloRoutes.tripPlanning]);
  });

  testWidgets('ignores repeated selection of current route', (tester) async {
    final requests = <String>[];

    await tester.pumpWidget(host(onNavigate: requests.add));

    final bar = navigation(tester);

    bar.onDestinationSelected!(0);

    await tester.pumpAndSettle();

    expect(requests, isEmpty);
  });

  testWidgets('renders on a narrow mobile viewport', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host(selectedRoute: SoloRoutes.connectMe));

    await tester.pumpAndSettle();

    expect(navigation(tester).selectedIndex, 2);
    expect(find.byType(NavigationDestination), findsNWidgets(5));

    expect(tester.takeException(), isNull);
  });
}
