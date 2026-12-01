import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/authentication/presentation/views/login_screen.dart';

void main() {
  Widget createApp() {
    return const MaterialApp(home: LoginScreen());
  }

  group('LoginScreen widget tests', () {
    testWidgets('renders login screen', (tester) async {
      await tester.pumpWidget(createApp());

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/branding/logo/solomate_logo_transparent.png',
        ),
        findsOneWidget,
      );
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Email or Username'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Log In'), findsOneWidget);
    });

    testWidgets('shows validation errors', (tester) async {
      await tester.pumpWidget(createApp());

      final submit = find.byKey(const Key('login_submit'));

      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();

      await tester.tap(submit);
      await tester.pump();

      final identifierField = find.byKey(const Key('login_identifier'));

      final passwordField = find.byKey(const Key('login_password'));

      final identifierDecorator = tester.widget<InputDecorator>(
        find.descendant(
          of: identifierField,
          matching: find.byType(InputDecorator),
        ),
      );

      final passwordDecorator = tester.widget<InputDecorator>(
        find.descendant(
          of: passwordField,
          matching: find.byType(InputDecorator),
        ),
      );

      expect(
        identifierDecorator.decoration.errorText,
        'Enter your email or username',
      );

      expect(passwordDecorator.decoration.errorText, 'Enter your password');
    });
    testWidgets('supports password visibility', (tester) async {
      await tester.pumpWidget(createApp());

      final passwordFinder = find.byKey(const Key('login_password'));

      EditableText editableText() {
        return tester.widget<EditableText>(
          find.descendant(
            of: passwordFinder,
            matching: find.byType(EditableText),
          ),
        );
      }

      expect(editableText().obscureText, true);

      final visibility = find.byKey(const Key('login_visibility'));

      await tester.ensureVisible(visibility);
      await tester.pumpAndSettle();

      await tester.tap(visibility);
      await tester.pump();

      expect(editableText().obscureText, false);
    });

    testWidgets('rejects invalid email input', (tester) async {
      await tester.pumpWidget(createApp());

      await tester.enterText(
        find.byKey(const Key('login_identifier')),
        'traveler@',
      );

      await tester.enterText(
        find.byKey(const Key('login_password')),
        'TestPassword123!',
      );

      final submit = find.byKey(const Key('login_submit'));

      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();

      await tester.tap(submit);
      await tester.pump();

      expect(find.text('Enter a valid email address'), findsOneWidget);
    });
  });
}
