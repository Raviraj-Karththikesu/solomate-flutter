import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/trip_planning/presentation/trip_map.dart';

void main() {
  const stops = [
    MapStop(label: 'Nine Arch Bridge', latitude: 6.8767, longitude: 81.0603),
    MapStop(label: 'Little Adams Peak', latitude: 6.8683, longitude: 81.0489),
    MapStop(
      label: 'Ravana Falls',
      latitude: 6.8402,
      longitude: 81.0511,
      day: 2,
    ),
  ];

  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: SizedBox(width: 400, height: 600, child: child)),
  );

  testWidgets('shows a real map with a numbered pin per stop', (tester) async {
    await tester.pumpWidget(host(const TripMap(stops: stops)));

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(TileLayer), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('draws a dashed outline when no driving route exists', (
    tester,
  ) async {
    await tester.pumpWidget(host(const TripMap(stops: stops)));

    expect(find.byType(PolylineLayer), findsOneWidget);
    expect(find.textContaining('Straight-line outline'), findsWidgets);
  });

  testWidgets('renders nothing for an empty stop list', (tester) async {
    await tester.pumpWidget(host(const TripMap(stops: [])));

    expect(find.byType(FlutterMap), findsNothing);
  });

  testWidgets('full-screen map lists the route by day', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const TripMapScreen(title: 'Ella Getaway', stops: stops),
      ),
    );

    expect(find.text('Ella Getaway'), findsOneWidget);
    expect(find.text('Day 1'), findsOneWidget);
    expect(find.text('Day 2'), findsOneWidget);
    expect(find.text('Ravana Falls'), findsWidgets);
  });
}
