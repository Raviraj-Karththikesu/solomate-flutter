import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/authentication/presentation/views/otp_screen.dart';

void main() {
  Widget createApp() {
    return const MaterialApp(home: OtpScreen());
  }

  void configureView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
  }

  void resetView(WidgetTester tester) {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }

  group('OtpScreen Widget Tests', () {
    testWidgets('renders all six OTP fields', (tester) async {
      configureView(tester);

      await tester.pumpWidget(createApp());

      expect(find.text('Verify Your Account'), findsOneWidget);

      for (var i = 0; i < 6; i++) {
        expect(find.byKey(Key('otp_digit_$i')), findsOneWidget);
      }

      expect(find.byKey(const Key('otp_verify')), findsOneWidget);

      resetView(tester);
    });

    testWidgets('OTP fields accept numeric input', (tester) async {
      configureView(tester);

      await tester.pumpWidget(createApp());

      final firstDigit = find.byKey(const Key('otp_digit_0'));

      await tester.enterText(firstDigit, 'a5');
      await tester.pump();

      expect(tester.widget<TextField>(firstDigit).controller!.text, '5');

      resetView(tester);
    });

    testWidgets('Verify does not simulate successful verification', (
      tester,
    ) async {
      configureView(tester);

      await tester.pumpWidget(createApp());

      for (var i = 0; i < 6; i++) {
        await tester.enterText(find.byKey(Key('otp_digit_$i')), '${i + 1}');
      }

      final verifyButton = find.byKey(const Key('otp_verify'));

      await tester.ensureVisible(verifyButton);
      await tester.tap(verifyButton);
      await tester.pump();

      expect(
        find.text('OTP verification is not connected yet.'),
        findsOneWidget,
      );

      resetView(tester);
    });
  });
}
