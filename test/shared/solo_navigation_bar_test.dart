import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/routing/solo_router.dart';
import 'package:solomate_flutter/core/theme/solo_theme.dart';
import 'package:solomate_flutter/shared/widgets/solo_navigation_bar.dart';

void main() {
  const allRoutes = {
    SoloRoutes.home,
    SoloRoutes.explore,
    SoloRoutes.connectMe,
    SoloRoutes.tripPlanning,
    SoloRoutes.helpMe,
  };

  const order = [
    SoloRoutes.home,
    SoloRoutes.explore,
    SoloRoutes.connectMe,
    SoloRoutes.tripPlanning,
    SoloRoutes.helpMe,
  ];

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

  Finder item(String route) => find.byKey(Key('nav_$route'));

  List<String> labels(WidgetTester tester) => [
    for (final route in order)
      if (tester.any(item(route)))
        tester
            .widget<Text>(
              find.descendant(of: item(route), matching: find.byType(Text)),
            )
            .data!,
  ];

  /// The selected item's label is bold.
  bool isSelected(WidgetTester tester, String route) =>
      tester
          .widget<Text>(
            find.descendant(of: item(route), matching: find.byType(Text)),
          )
          .style
          ?.fontWeight ==
      FontWeight.w700;

  testWidgets('renders five destinations in common order', (tester) async {
    await tester.pumpWidget(host());

    expect(labels(tester), [
      'Home',
      'Explore',
      'Connect Me',
      'Trip Planning',
      'Help Me',
    ]);

    expect(isSelected(tester, SoloRoutes.home), isTrue);
    expect(isSelected(tester, SoloRoutes.explore), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('displays only available registered destinations', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        availableRoutes: const {
          SoloRoutes.home,
          SoloRoutes.explore,
          SoloRoutes.notifications,
          '/unsupported',
        },
      ),
    );

    expect(labels(tester), ['Home', 'Explore']);
  });

  testWidgets('hides navigation when fewer than two routes exist', (
    tester,
  ) async {
    for (final routes in [
      <String>{},
      {SoloRoutes.home},
    ]) {
      await tester.pumpWidget(host(availableRoutes: routes));

      expect(item(SoloRoutes.home), findsNothing);
    }
  });

  testWidgets('hides navigation for an unavailable selection', (tester) async {
    await tester.pumpWidget(
      host(
        selectedRoute: SoloRoutes.connectMe,
        availableRoutes: const {SoloRoutes.home, SoloRoutes.explore},
      ),
    );

    expect(item(SoloRoutes.home), findsNothing);
  });

  testWidgets('reports the correct selected destination', (tester) async {
    final requests = <String>[];

    await tester.pumpWidget(host(onNavigate: requests.add));

    await tester.tap(item(SoloRoutes.tripPlanning));

    await tester.pumpAndSettle();

    expect(requests, [SoloRoutes.tripPlanning]);
  });

  testWidgets('ignores repeated selection of current route', (tester) async {
    final requests = <String>[];

    await tester.pumpWidget(host(onNavigate: requests.add));

    await tester.tap(item(SoloRoutes.home));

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

    expect(isSelected(tester, SoloRoutes.connectMe), isTrue);
    expect(labels(tester), hasLength(5));

    expect(tester.takeException(), isNull);
  });
}
