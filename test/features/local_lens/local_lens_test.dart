import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/local_lens/domain/local_lens_models.dart';
import 'package:solomate_flutter/features/local_lens/infrastructure/local_lens_api_repository.dart';
import 'package:solomate_flutter/features/local_lens/presentation/local_lens_view.dart';

const _categories =
    '[{"categoryId":"1","name":"Food","slug":"food","isActive":true},'
    '{"categoryId":"2","name":"Local Guide","slug":"local-guide","isActive":true}]';

String _listings(List<String> titles, {String slug = 'food'}) {
  final items = [
    for (var i = 0; i < titles.length; i++)
      '{"listingId":"id$i","title":"${titles[i]}","description":"About ${titles[i]}",'
          '"listingType":"Food experience","categoryName":"Food","categorySlug":"$slug",'
          '"businessName":"Ceylon Kitchen Trails","locationLabel":"Kandy city",'
          '"priceMin":3500,"priceMax":5000,"currencyCode":"LKR",'
          '"updatedAt":"2026-12-02T01:00:00Z"}',
  ];

  return '{"items":[${items.join(',')}],"page":1,"pageSize":20,"total":${titles.length}}';
}

final class _Transport implements ApiTransport {
  _Transport(this.respond);

  final ApiResponse Function(ApiRequest request) respond;
  final requests = <ApiRequest>[];

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);

    return respond(request);
  }
}

LocalLensApiRepository _repo(_Transport transport) => LocalLensApiRepository(
  ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport),
);

ApiResponse _ok(String body) => ApiResponse(statusCode: 200, body: body);

void main() {
  group('LocalLensListing.priceLabel', () {
    LocalLensListing with_(double? min, double? max, [String? currency]) =>
        LocalLensListing(
          id: 'x',
          title: 't',
          description: null,
          listingType: '',
          categoryName: 'Food',
          categorySlug: 'food',
          businessName: 'b',
          locationLabel: null,
          priceMin: min,
          priceMax: max,
          currencyCode: currency,
        );

    test('range with thousands separators', () {
      expect(with_(3500, 12000, 'LKR').priceLabel, 'LKR 3,500 - 12,000');
    });
    test('from-price and single price', () {
      expect(with_(3500, null, 'LKR').priceLabel, 'From LKR 3,500');
      expect(with_(4000, 4000, 'LKR').priceLabel, 'LKR 4,000');
    });
    test('no price', () {
      expect(with_(null, null).priceLabel, isNull);
    });
  });

  group('LocalLensApiRepository', () {
    test('reads categories and listings from the server shape', () async {
      final transport = _Transport(
        (r) => r.uri.path.endsWith('categories')
            ? _ok(_categories)
            : _ok(_listings(['Kandy street food evening walk'])),
      );
      final repo = _repo(transport);

      final categories = await repo.categories();
      expect(categories.map((c) => c.slug), ['food', 'local-guide']);

      final page = await repo.listings(categorySlug: 'food', search: ' Kandy ');
      expect(page.total, 1);
      expect(page.items.single.title, 'Kandy street food evening walk');
      expect(page.items.single.priceLabel, 'LKR 3,500 - 5,000');
      expect(transport.requests.last.uri.queryParameters['category'], 'food');
      expect(transport.requests.last.uri.queryParameters['search'], 'Kandy');
    });

    test('a malformed listing is an invalid response, not a crash', () async {
      final repo = _repo(_Transport((_) => _ok('{"items":[{"title":1}]}')));

      await expectLater(repo.listings(), throwsA(anything));
    });
  });

  group('LocalLensView', () {
    Widget host(LocalLensApiRepository repo) => MaterialApp(
      home: Scaffold(body: LocalLensView(repository: repo)),
    );

    testWidgets('shows server categories and listings, filters by category', (
      tester,
    ) async {
      final transport = _Transport((r) {
        if (r.uri.path.endsWith('categories')) return _ok(_categories);
        return _ok(
          r.uri.queryParameters['category'] == 'local-guide'
              ? _listings(['Sigiriya village guided walk'], slug: 'local-guide')
              : _listings(['Kandy street food evening walk', 'Another']),
        );
      });

      await tester.pumpWidget(host(_repo(transport)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lens_chip_food')), findsOneWidget);
      expect(find.byKey(const Key('lens_chip_local-guide')), findsOneWidget);
      expect(find.text('Kandy street food evening walk'), findsOneWidget);

      await tester.tap(find.byKey(const Key('lens_chip_local-guide')));
      await tester.pumpAndSettle();

      expect(find.text('Sigiriya village guided walk'), findsOneWidget);
      expect(find.text('Kandy street food evening walk'), findsNothing);
    });

    testWidgets('empty result explains itself', (tester) async {
      final transport = _Transport(
        (r) => r.uri.path.endsWith('categories')
            ? _ok(_categories)
            : _ok(_listings([])),
      );

      await tester.pumpWidget(host(_repo(transport)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lens_empty')), findsOneWidget);
    });

    testWidgets('a failed load can be retried', (tester) async {
      var fail = true;
      final transport = _Transport((r) {
        if (r.uri.path.endsWith('categories')) return _ok(_categories);
        return fail
            ? const ApiResponse(statusCode: 500, body: '{}')
            : _ok(_listings(['Recovered']));
      });

      await tester.pumpWidget(host(_repo(transport)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lens_error')), findsOneWidget);

      fail = false;
      await tester.tap(find.byKey(const Key('lens_retry')));
      await tester.pumpAndSettle();

      expect(find.text('Recovered'), findsOneWidget);
    });

    testWidgets('opens a listing in full without promising booking', (
      tester,
    ) async {
      final transport = _Transport(
        (r) => r.uri.path.endsWith('categories')
            ? _ok(_categories)
            : _ok(_listings(['Kandy street food evening walk'])),
      );

      await tester.pumpWidget(host(_repo(transport)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lens_card_id0')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lens_detail_title')), findsOneWidget);
      expect(find.text('By Ceylon Kitchen Trails'), findsOneWidget);
      expect(find.byKey(const Key('lens_detail_note')), findsOneWidget);
    });
  });
}
