import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/shared/widgets/solo_notice.dart';

void main() {
  testWidgets('driving suppresses only the visual banner until released', (tester) async {
    late SoloNotice notice;
    final event = Object();
    final driving = Object();
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => SoloNoticeHost(child: child!),
      home: Builder(builder: (context) {
        notice = SoloNotice.of(context);
        return const Scaffold(body: Text('Live navigation'));
      }),
    ));
    notice.showIncoming(event, const Text('Incoming chat'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Incoming chat'), findsOneWidget);
    notice.suspendVisualAlerts(driving);
    await tester.pump();
    await tester.pump();
    expect(find.text('Incoming chat'), findsNothing);
    expect(find.text('Live navigation'), findsOneWidget);
    notice.resumeVisualAlerts(driving);
    await tester.pump();
    await tester.pump();
    expect(find.text('Incoming chat'), findsOneWidget);
    notice.clearIncoming(event);
    await tester.pump();
    await tester.pump();
    expect(find.text('Incoming chat'), findsNothing);
  });
}
