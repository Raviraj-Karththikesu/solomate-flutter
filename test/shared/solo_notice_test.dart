import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/shared/widgets/solo_notice.dart';

void main() {
  testWidgets('local feedback stays visible after route replacement', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => SoloNoticeHost(child: child!),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                SoloNotice.of(context).show(
                  const NoticeMessage(
                    kind: NoticeKind.success,
                    content: Text('Trip completed.'),
                  ),
                );
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('Trip details')),
                  ),
                );
              },
              child: const Text('Complete'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Complete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Trip details'), findsOneWidget);
    expect(find.text('Trip completed.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.byKey(const ValueKey('solo_notice_dismiss')));
    await tester.pumpAndSettle();
    expect(find.text('Trip completed.'), findsNothing);
  });

  testWidgets('incoming popup takes precedence and local feedback resumes', (
    tester,
  ) async {
    late SoloNotice notice;
    final token = Object();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => SoloNoticeHost(child: child!),
        home: Builder(
          builder: (context) {
            notice = SoloNotice.of(context);
            return const Scaffold(body: Text('Home'));
          },
        ),
      ),
    );
    notice.show(const NoticeMessage(content: Text('Local update')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Local update'), findsOneWidget);
    notice.showIncoming(token, const Text('Incoming event'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Incoming event'), findsOneWidget);
    expect(find.text('Local update'), findsNothing);
    notice.clearIncoming(token);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Local update'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('Local update'), findsNothing);
  });

  testWidgets('duplicate queued feedback is suppressed and action works', (
    tester,
  ) async {
    late SoloNotice notice;
    var invoked = false;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => SoloNoticeHost(child: child!),
        home: Builder(
          builder: (context) {
            notice = SoloNotice.of(context);
            return const Scaffold();
          },
        ),
      ),
    );
    const item = NoticeMessage(content: Text('Saved'));
    notice.show(item);
    notice.show(item);
    notice.show(
      NoticeMessage(
        content: const Text('Verify first'),
        action: NoticeAction(
          label: 'Verify email',
          onPressed: () => invoked = true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('solo_notice_dismiss')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Saved'), findsNothing);
    await tester.tap(find.text('Verify email'));
    await tester.pumpAndSettle();
    expect(invoked, isTrue);
  });
}
