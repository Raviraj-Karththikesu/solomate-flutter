import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/local_lens/infrastructure/local_lens_api_repository.dart';
import 'package:solomate_flutter/features/local_lens/presentation/place_local_lens_section.dart';

final class _Server implements ApiTransport {
  _Server(this.items);

  final List<Map<String, Object?>> items;
  Uri? last;

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    last = request.uri;

    return ApiResponse(
      statusCode: 200,
      body: jsonEncode({
        'items': items,
        'page': 1,
        'pageSize': 10,
        'total': items.length,
      }),
    );
  }
}

LocalLensApiRepository _repo(_Server server) => LocalLensApiRepository(
  ApiClient(config: ApiConfig('https://localhost:7120'), transport: server),
);

Future<void> _show(WidgetTester tester, _Server server) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PlaceLocalLensSection(
            repository: _repo(server),
            attractionId: 'place-1',
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('shows the Local Lens content of that place only', (
    tester,
  ) async {
    final server = _Server([
      {
        'listingId': 'l1',
        'title': 'Guided visit with a local host',
        'description': 'Learn the story behind the statue.',
        'listingType': 'Service',
        'categoryName': 'Guides',
        'categorySlug': 'guides',
        'businessName': 'Ceylon Kitchen Trails',
        'locationLabel': 'Near the statue',
        'attractionId': 'place-1',
        'priceMin': 1000,
        'priceMax': 2000,
        'currencyCode': 'LKR',
      },
    ]);

    await _show(tester, server);

    expect(find.byKey(const Key('place_local_lens')), findsOneWidget);
    expect(find.text('Local Lens at this place'), findsOneWidget);
    expect(find.text('Guided visit with a local host'), findsOneWidget);
    expect(find.textContaining('Ceylon Kitchen Trails'), findsOneWidget);
    expect(find.textContaining('LKR'), findsOneWidget);
    // The request is scoped to the place being viewed.
    expect(server.last!.queryParameters['attractionId'], 'place-1');
  });

  testWidgets('a place with no Local Lens content shows nothing', (
    tester,
  ) async {
    await _show(tester, _Server(const []));

    expect(find.byKey(const Key('place_local_lens')), findsNothing);
    expect(find.text('Local Lens at this place'), findsNothing);
  });
}
