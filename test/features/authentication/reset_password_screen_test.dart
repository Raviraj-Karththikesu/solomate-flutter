import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/authentication/presentation/views/reset_password_screen.dart';

void main() {
  Widget createApp() {
    return const MaterialApp(home: ResetPasswordScreen());
  }

  void configureView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
  }

  void resetView(WidgetTester tester) {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }

  group('ResetPasswordScreen Widget Tests', () {
    testWidgets('renders both password fields', (tester) async {
      configureView(tester);

      await tester.pumpWidget(createApp());

      expect(find.byKey(const Key('reset_password')), findsOneWidget);
      expect(find.byKey(const Key('reset_confirm_password')), findsOneWidget);
      expect(find.byKey(const Key('reset_submit')), findsOneWidget);

      resetView(tester);
    });

    testWidgets('password visibility can be toggled', (tester) async {
      configureView(tester);

      await tester.pumpWidget(createApp());

      final password = find.byKey(const Key('reset_password'));

      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: password,
                matching: find.byType(EditableText),
              ),
            )
            .obscureText,
        isTrue,
      );

      final visibility = find.descendant(
        of: password,
        matching: find.byTooltip('Show password'),
      );

      await tester.tap(visibility);
      await tester.pump();

      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: password,
                matching: find.byType(EditableText),
              ),
            )
            .obscureText,
        isFalse,
      );

      resetView(tester);
    });

    testWidgets('empty submission displays validation errors', (tester) async {
      configureView(tester);

      await tester.pumpWidget(createApp());

      final submit = find.byKey(const Key('reset_submit'));

      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();

      expect(find.text('Enter your new password'), findsOneWidget);
      expect(find.text('Confirm your new password'), findsOneWidget);

      resetView(tester);
    });

    testWidgets('valid passwords do not simulate reset success', (
      tester,
    ) async {
      configureView(tester);

      await tester.pumpWidget(createApp());

      const password = 'Strong-Passphrase-123!';

      await tester.enterText(find.byKey(const Key('reset_password')), password);

      await tester.enterText(
        find.byKey(const Key('reset_confirm_password')),
        password,
      );

      final submit = find.byKey(const Key('reset_submit'));

      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();

      expect(find.text('Password reset is not connected yet.'), findsOneWidget);

      resetView(tester);
    });
  });
}
