import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/presentation/connect_widgets.dart';

void main() {
  Future<void> launch(
    WidgetTester tester,
    Future<void> Function(BuildContext context) action,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => action(context),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  test('flags come only from known countries', () {
    expect(flagFor('Sri Lanka'), isNotEmpty);
    expect(flagFor('lk'), flagFor('Sri Lanka'));
    expect(flagFor('Atlantis'), isEmpty);
    expect(flagFor(null), isEmpty);
  });

  testWidgets('send-request dialog returns true only on confirm', (
    tester,
  ) async {
    bool? result;
    await launch(tester, (context) async {
      result = await showSendRequestDialog(context, 'Tharushi Silva');
    });

    expect(find.text('Send Connection Request?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('send_request_confirm')));
    await tester.pumpAndSettle();
    expect(result, isTrue);

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('send_request_cancel')));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('sent dialog shows the three progress steps', (tester) async {
    await launch(tester, (context) => showRequestSentDialog(context, 'Nimal'));

    expect(find.text('Connection Request Sent!'), findsOneWidget);
    expect(find.text('Request Sent'), findsOneWidget);
    expect(find.text('Pending Response'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);

    await tester.tap(find.byKey(const Key('request_sent_back')));
    await tester.pumpAndSettle();
    expect(find.text('Connection Request Sent!'), findsNothing);
  });

  testWidgets('accepted dialog offers Start Chat', (tester) async {
    bool? chat;
    await launch(tester, (context) async {
      chat = await showAcceptedDialog(context, 'Nimal');
    });

    expect(find.text('Connection Request Accepted!'), findsOneWidget);
    await tester.tap(find.byKey(const Key('accepted_start_chat')));
    await tester.pumpAndSettle();
    expect(chat, isTrue);
  });
}
