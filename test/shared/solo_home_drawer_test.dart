import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/shared/widgets/solo_home_drawer.dart';

void main() {
  testWidgets('drawer opens and closes before dispatching destination', (tester) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    var selected = '';
    void choose(String value) => selected = value;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      key: scaffoldKey,
      drawer: SoloHomeDrawer(
        name: 'Traveler', unread: 2,
        onProfile: () => choose('profile'), onSaved: () => choose('saved'),
        onPack: () => choose('pack'), onMessages: () => choose('messages'),
        onNotifications: () => choose('notifications'), onSettings: () => choose('settings'),
        onSafety: () => choose('safety'), onSupport: () => choose('support'),
      ),
      body: const Center(child: Text('Home')),
    )));
    scaffoldKey.currentState!.openDrawer();
    await tester.pumpAndSettle();
    expect(scaffoldKey.currentState!.isDrawerOpen, isTrue);
    await tester.tap(find.byKey(const ValueKey('drawer_saved')));
    await tester.pumpAndSettle();
    expect(selected, 'saved');
    expect(scaffoldKey.currentState!.isDrawerOpen, isFalse);
  });
}
