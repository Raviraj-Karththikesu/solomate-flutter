import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/app/solo_app.dart';
import 'package:solomate_flutter/core/theme/solo_palette.dart';
import 'package:solomate_flutter/features/onboarding/presentation/onboarding_flow.dart';

void main() {
  // No saved sign-in on this test device.
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('renders the SoloMate root application', (tester) async {
    await tester.pumpWidget(const SoloApp());

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/branding/logo/solomate_logo.png',
      ),
      findsOneWidget,
    );
    expect(find.text('Getting SoloMate ready...'), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('activates the centralized SoloMate theme', (tester) async {
    await tester.pumpWidget(const SoloApp());

    final context = tester.element(find.byType(Scaffold));

    final theme = Theme.of(context);

    expect(theme.useMaterial3, isTrue);
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, SoloPalette.forest);
    expect(theme.scaffoldBackgroundColor, SoloPalette.cream);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));

    expect(app.debugShowCheckedModeBanner, isFalse);
  });

  testWidgets('does not expose unsupported actions', (tester) async {
    await tester.pumpWidget(const SoloApp());

    expect(find.text('Getting SoloMate ready...'), findsOneWidget);

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);

    expect(find.text('Flutter Demo Home Page'), findsNothing);
  });

  testWidgets('renders on a narrow mobile viewport', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const SoloApp());

    expect(find.text('Getting SoloMate ready...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Logo asset verification.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/branding/logo/solomate_logo.png',
      ),
      findsOneWidget,
    );

    // Let the launch check for a saved sign-in finish (none here), so the
    // onboarding (and its own splash timer) has started.
    for (
      var i = 0;
      i < 20 && find.byType(OnboardingFlow).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(OnboardingFlow), findsOneWidget);

    // Advance Splash without waiting for infinite animation.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      find.text('Explore Places\nby Your Interests', findRichText: true),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
