import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/presentation/connect_widgets.dart';
import 'package:solomate_flutter/shared/widgets/solo_notice.dart';

void main() {
  Future<void> launch(
    WidgetTester tester,
    Future<void> Function(BuildContext context) action,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => SoloNoticeHost(child: child!),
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
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w.runtimeType == Text && (w as Text).data == 'go',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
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

    expect(
      find.byWidgetPredicate(
        (w) =>
            w.runtimeType == Text &&
            (w as Text).data == 'Send Connection Request?',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('send_request_confirm')));
    await tester.pumpAndSettle();
    expect(result, isTrue);

    await tester.tap(
      find.byWidgetPredicate(
        (w) => w.runtimeType == Text && (w as Text).data == 'go',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('send_request_cancel')));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('sent confirmation is a non-modal header popup', (tester) async {
    await launch(tester, (context) => showRequestSentDialog(context, 'Nimal'));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.runtimeType == Text &&
            (w as Text).data == 'Connection Request Sent!',
      ),
      findsOneWidget,
    );
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(SoloNoticeCard), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w.runtimeType == Text && (w as Text).data == 'go',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('solo_notice_dismiss')));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.runtimeType == Text &&
            (w as Text).data == 'Connection Request Sent!',
      ),
      findsNothing,
    );
  });

  testWidgets('accepted dialog offers Start Chat', (tester) async {
    bool? chat;
    await launch(tester, (context) async {
      chat = await showAcceptedDialog(context, 'Nimal');
    });

    expect(
      find.byWidgetPredicate(
        (w) =>
            w.runtimeType == Text &&
            (w as Text).data == 'Connection Request Accepted!',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('accepted_start_chat')));
    await tester.pumpAndSettle();
    expect(chat, isTrue);
  });
}
