import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/authentication/presentation/views/forgot_password_screen.dart';

void main() {
  Widget createApp({VoidCallback? onPreviewContinue}) {
    return MaterialApp(
      home: ForgotPasswordScreen(onPreviewContinue: onPreviewContinue),
    );
  }

  group('ForgotPasswordScreen widget tests', () {
    testWidgets('renders Forgot Password screen', (tester) async {
      await tester.pumpWidget(
        createApp(onPreviewContinue: () {}),
      );

      expect(find.text('Forgot Password?'), findsOneWidget);
      expect(find.byKey(const Key('forgot_contact')), findsOneWidget);
      expect(find.byKey(const Key('forgot_send')), findsOneWidget);
    });

    testWidgets('shows validation for empty contact', (tester) async {
      await tester.pumpWidget(
        createApp(onPreviewContinue: () {}),
      );

      final submit = find.byKey(const Key('forgot_send'));

      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pump();

      expect(find.text('Enter your email or mobile number'), findsOneWidget);

      expect(find.text('Frontend Preview'), findsNothing);
    });

    testWidgets('rejects invalid contact', (tester) async {
      await tester.pumpWidget(
        createApp(onPreviewContinue: () {}),
      );

      await tester.enterText(
        find.byKey(const Key('forgot_contact')),
        'invalid-contact',
      );

      final submit = find.byKey(const Key('forgot_send'));

      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pump();

      expect(
        find.text('Enter a valid email or Sri Lankan mobile number'),
        findsOneWidget,
      );
    });

    testWidgets('valid email opens safe preview confirmation', (tester) async {
      await tester.pumpWidget(
        createApp(onPreviewContinue: () {}),
      );

      await tester.enterText(
        find.byKey(const Key('forgot_contact')),
        'traveler@example.com',
      );

      final submit = find.byKey(const Key('forgot_send'));

      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.text('Frontend Preview'), findsOneWidget);
      expect(find.text('Continue Preview'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      expect(
        find.text(
          'No reset email or OTP will be sent. '
          'Continue to the Recovery OTP preview?',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Frontend Preview'), findsNothing);
    });

    testWidgets('valid mobile opens preview and continues safely', (
      tester,
    ) async {
      var continued = false;

      await tester.pumpWidget(
        createApp(
          onPreviewContinue: () {
            continued = true;
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('forgot_contact')),
        '+94771234567',
      );

      final submit = find.byKey(const Key('forgot_send'));

      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.text('Frontend Preview'), findsOneWidget);

      await tester.tap(find.text('Continue Preview'));
      await tester.pumpAndSettle();

      expect(continued, isTrue);
      expect(find.text('Frontend Preview'), findsNothing);
    });
  });
}
