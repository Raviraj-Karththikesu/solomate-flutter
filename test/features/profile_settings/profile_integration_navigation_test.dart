import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/profile_settings/presentation/views/profile_settings_preview.dart';

void main() {
  testWidgets('profile preview routes to all approved collection screens', (
    tester,
  ) async {
    await tester.pumpWidget(const ProfileSettingsPreviewApp());
    await tester.pumpAndSettle();

    expect(
      find.text('DESIGN PREVIEW — no live account or API'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Emergency contacts'), 150.0);
    await tester.tap(find.text('Emergency contacts'));
    await tester.pumpAndSettle();
    expect(find.text('No emergency contacts'), findsOneWidget);
    expect(find.text('Add emergency contact'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Saved places'), 150.0);
    await tester.tap(find.text('Saved places'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing saved yet'), findsOneWidget);
    expect(find.text('Add place'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Travel interests'), 150.0);
    await tester.tap(find.text('Travel interests'));
    await tester.pumpAndSettle();
    expect(find.text('No saved interests'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
  });
}
