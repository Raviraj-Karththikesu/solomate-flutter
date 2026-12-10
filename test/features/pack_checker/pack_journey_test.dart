import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/pack_checker/pack_checker_screen.dart';
import 'package:solomate_flutter/features/pack_checker/pack_store.dart';
import 'package:solomate_flutter/features/pack_checker/pack_models.dart';
import 'package:solomate_flutter/features/pack_checker/pack_style.dart';

void main() {
  testWidgets(
    'quick add, batch add, tick and untick, handover and verify checkout',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = PackStore(
        'traveler',
        read: (_) async => null,
        write: (_, _) async {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PackCheckerScreen(traveler: 'traveler', store: store),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      Future<void> button(String text) => tap(find.text(text).last);
      expect(find.text('3 / 5'), findsOneWidget);
      await button('Add Item');
      await button('Camera');
      expect(find.text('3 / 6'), findsOneWidget);
      await button('Common Items');
      await button('Water Bottle');
      await button('Laptop');
      await button('Add selected items');
      expect(store.trip!.items.length, 8);
      await button('My Items');
      await tester.enterText(find.byType(TextField), 'Camera');
      await tester.pumpAndSettle();
      await tap(find.byType(Checkbox));
      expect(store.trip!.items[5].status, PackStatus.packed);
      await tap(find.byType(Checkbox));
      expect(store.trip!.items[5].status, PackStatus.inUse);
      await button('Handover');
      await button('Laundry');
      await button('Confirm handover');
      expect(store.trip!.items[5].holder, 'Laundry');
      await button('Trip Mode');
      await button('Going Out');
      await button('Alerts');
      expect(find.text('Going out?'), findsOneWidget);
      expect(find.text('Attention!'), findsNothing);
      await tap(
        find.descendant(
          of: find.ancestor(
            of: find.textContaining('Collect your Camera'),
            matching: find.byType(PackBox),
          ),
          matching: find.text('Mark as received'),
        ),
      );
      await button('With Me');
      expect(store.trip!.items[5].status, PackStatus.withMe);
      await button('Start checkout review');
      expect(find.text('Attention!'), findsOneWidget);
      expect(find.text('All Set!'), findsNothing);
      await tap(find.text('Intentionally left behind').first);
      expect(find.textContaining('high-priority item'), findsOneWidget);
      await button('Confirm leaving');
      while (store.trip!.items.any((i) => !i.status.resolved)) {
        await tap(find.text('Mark as collected').first);
      }
      expect(find.text('All Set!'), findsOneWidget);
      await button('Continue My Journey');
      expect(find.text('7 / 8'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    },
  );
}
