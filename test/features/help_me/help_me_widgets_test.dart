import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/help_me/domain/help_models.dart';
import 'package:solomate_flutter/features/help_me/presentation/help_me_widgets.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('shows an honest note when no verified directory exists', (
    tester,
  ) async {
    await tester.pumpWidget(host(const EmergencyGrid(contacts: [])));

    expect(find.byKey(const Key('emergency_unavailable')), findsOneWidget);
    expect(find.textContaining('never contacts them'), findsOneWidget);
  });

  testWidgets('lists only the numbers the server returned', (tester) async {
    await tester.pumpWidget(
      host(
        const SingleChildScrollView(
          child: EmergencyGrid(
            contacts: [
              {'name': 'Ambulance', 'phoneNumber': '1990'},
              {'name': 'Police', 'phoneNumber': '119'},
            ],
          ),
        ),
      ),
    );

    expect(find.text('1990'), findsOneWidget);
    expect(find.text('119'), findsOneWidget);
    expect(find.textContaining('Sri Lanka'), findsOneWidget);
  });

  testWidgets('tapping a service opens its detail with call and copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const SingleChildScrollView(
          child: EmergencyGrid(
            contacts: [
              {'name': 'Ambulance', 'phoneNumber': '1990'},
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('emergency_Ambulance')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('emergency_number')), findsOneWidget);
    expect(find.byKey(const Key('emergency_call')), findsOneWidget);
    expect(find.byKey(const Key('emergency_copy')), findsOneWidget);
    expect(find.text('What to tell the operator'), findsOneWidget);
  });

  testWidgets('request progress follows the server status', (tester) async {
    await tester.pumpWidget(
      host(const RequestProgress(status: HelpStatus.onTheWay)),
    );

    expect(find.text('On the Way'), findsOneWidget);
    expect(find.text('Accepted by Helper'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
  });

  testWidgets('searching panel shows the three steps', (tester) async {
    await tester.pumpWidget(
      host(const SearchingPanel(status: HelpStatus.searching)),
    );

    expect(find.text('Searching for a Nearby Helper'), findsOneWidget);
    expect(find.text('Help Request Created'), findsOneWidget);
    expect(find.text('Waiting for Acceptance'), findsOneWidget);
  });

  testWidgets('cancel sheet returns the reason, or null when kept', (
    tester,
  ) async {
    String? result = 'unset';

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => result = await showCancelSheet(context),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cancel_keep')));
    await tester.pumpAndSettle();
    expect(result, isNull);

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cancel_confirm')));
    await tester.pumpAndSettle();
    expect(result, cancelReasons.first);
  });
}
