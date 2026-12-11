import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/home/application/destination_catalog.dart';
import 'package:solomate_flutter/features/home/application/saved_places_store.dart';
import 'package:solomate_flutter/features/home/presentation/views/explore_tab.dart';
import 'package:solomate_flutter/features/profile_settings/infrastructure/repositories/profile_collections_api_repository.dart';
import 'package:solomate_flutter/features/trip_planning/infrastructure/trip_planning_api_repository.dart';

/// Two districts with no catalogue places, and one live place in Vavuniya.
final class _Server implements ApiTransport {
  final asked = <String>[];
  bool failing = false;

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final path = request.uri.path;
    if (path.endsWith('/v1/districts')) {
      return ApiResponse(
        statusCode: 200,
        body: jsonEncode([
          {'id': _kandy, 'name': 'Kandy'},
          {'id': _vavuniya, 'name': 'Vavuniya'},
        ]),
      );
    }
    if (path.endsWith('/v1/attractions')) {
      return ApiResponse(
        statusCode: 200,
        body: jsonEncode({
          'items': <Object>[],
          'page': 1,
          'pageSize': 100,
          'totalCount': 0,
        }),
      );
    }
    if (path.endsWith('/v1/attractions/discover')) {
      final q = request.uri.queryParameters;
      asked.add('${q['districtId']} ${q['startLat']},${q['startLng']}');
      if (failing) return const ApiResponse(statusCode: 503, body: '{}');
      return ApiResponse(
        statusCode: 200,
        body: jsonEncode({
          'places': [
            {
              'placeId': 'p1',
              'displayName': 'Madukanda Vihara',
              'formattedAddress': 'Vavuniya',
              'distanceKm': 4.2,
            },
          ],
        }),
      );
    }
    return const ApiResponse(statusCode: 200, body: '[]');
  }
}

const _kandy = '00000000-0000-4000-8000-000000000001';
const _vavuniya = '00000000-0000-4000-8000-000000000002';

void main() {
  Future<_Server> start(WidgetTester tester, {bool failing = false}) async {
    final trips = _Server()..failing = failing;
    final api = ApiClient(
      config: ApiConfig('https://localhost:7120'),
      transport: trips,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExploreTab(
            catalog: DestinationCatalog(TripPlanningApiRepository(api)),
            saved: SavedPlacesStore(
              ProfileCollectionsApiRepository(api),
            ),
            onOpenDestination: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return trips;
  }

  testWidgets('searching a district with no catalogue places shows live ones', (
    tester,
  ) async {
    final trips = await start(tester);
    await tester.enterText(find.byKey(const Key('explore_search')), 'vavuniya');
    await tester.pumpAndSettle();

    expect(trips.asked, ['$_vavuniya 8.759352,80.500078']);
    expect(find.text('Madukanda Vihara'), findsOneWidget);
    expect(find.text('Add'), findsNothing);
  });

  testWidgets('choosing the district chip shows live places too', (
    tester,
  ) async {
    final trips = await start(tester);
    await tester.tap(find.byKey(const Key('explore_chip_$_vavuniya')));
    await tester.pumpAndSettle();

    expect(trips.asked, ['$_vavuniya 8.759352,80.500078']);
    expect(find.text('Madukanda Vihara'), findsOneWidget);
  });

  testWidgets('an unknown word still says nothing matches', (tester) async {
    final trips = await start(tester);
    await tester.enterText(find.byKey(const Key('explore_search')), 'zzzz');
    await tester.pumpAndSettle();

    expect(trips.asked, isEmpty);
    expect(find.byKey(const Key('explore_empty')), findsOneWidget);
  });

  testWidgets('a failed live search shows a message, not a crash', (
    tester,
  ) async {
    await start(tester, failing: true);
    await tester.tap(find.byKey(const Key('explore_chip_$_vavuniya')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Live search unavailable'), findsOneWidget);
    expect(find.text('Retry live search'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
