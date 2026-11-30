import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/onboarding/presentation/onboarding_flow.dart';

void main() {
  group('SoloMate Onboarding Flow', () {
    testWidgets('shows Splash with loading indicator', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: OnboardingFlow(onGetStarted: () {})),
      );

      expect(find.text('Getting SoloMate ready...'), findsOneWidget);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      expect(find.byKey(const ValueKey('splash')), findsOneWidget);
    });

    testWidgets('automatically advances through onboarding', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: OnboardingFlow(onGetStarted: () {})),
      );

      // Splash: 3 seconds.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(
        find.text('Explore Places\nby Your Interests', findRichText: true),
        findsOneWidget,
      );

      // Allow Explore page timer to finish.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(
        find.text('Find & Connect\nwith Solo Travelers', findRichText: true),
        findsOneWidget,
      );

      // Allow Connect Me page timer to finish.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(
        find.text('Get Help\nWhen You Need It', findRichText: true),
        findsOneWidget,
      );

      // Final page waits for user interaction.
      expect(find.byKey(const Key('onboarding_get_started')), findsOneWidget);
    });

    testWidgets('Get Started invokes callback', (tester) async {
      var started = false;

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingFlow(
            onGetStarted: () {
              started = true;
            },
          ),
        ),
      );

      // Reach the final page.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      final button = find.byKey(const Key('onboarding_get_started'));

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();

      expect(started, isTrue);
    });
  });
}
