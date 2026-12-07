import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/authentication/presentation/views/otp_screen.dart';

void main() {
  void configureView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    for (var i = 0; i < code.length; i++) {
      await tester.enterText(find.byKey(Key('otp_digit_$i')), code[i]);
    }
    await tester.pump();
  }

  testWidgets('live mode sends the code and continues on success', (
    tester,
  ) async {
    configureView(tester);
    String? sent;
    var continued = false;

    await tester.pumpWidget(
      MaterialApp(
        home: OtpScreen(
          destination: 't***@example.test',
          onVerify: (code) async {
            sent = code;
            return null;
          },
          onPreviewContinue: () => continued = true,
        ),
      ),
    );

    expect(find.textContaining('t***@example.test'), findsOneWidget);

    await enterCode(tester, '123456');
    await tester.tap(find.byKey(const Key('otp_verify')));
    await tester.pumpAndSettle();

    expect(sent, '123456');
    expect(continued, isTrue);
    expect(find.text('Preview verification'), findsNothing);
  });

  testWidgets('live mode shows the server error and stays on the screen', (
    tester,
  ) async {
    configureView(tester);
    var continued = false;

    await tester.pumpWidget(
      MaterialApp(
        home: OtpScreen(
          onVerify: (_) async => 'That code is incorrect or has expired.',
          onPreviewContinue: () => continued = true,
        ),
      ),
    );

    await enterCode(tester, '000000');
    await tester.tap(find.byKey(const Key('otp_verify')));
    await tester.pumpAndSettle();

    expect(continued, isFalse);
    expect(find.text('That code is incorrect or has expired.'), findsOneWidget);
  });

  testWidgets('resend is offered only in live mode', (tester) async {
    configureView(tester);
    var resent = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: OtpScreen(
          onVerify: (_) async => null,
          onResend: () async {
            resent++;
            return null;
          },
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('otp_resend')));
    await tester.pumpAndSettle();

    expect(resent, 1);
    expect(find.text('A new code has been sent.'), findsOneWidget);
  });
}
