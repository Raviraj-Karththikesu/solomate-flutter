import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/local_lens/domain/local_lens_models.dart';
import 'package:solomate_flutter/features/local_lens/infrastructure/local_lens_api_repository.dart';
import 'package:solomate_flutter/features/trip_planning/presentation/trip_local_lens.dart';
import 'package:solomate_flutter/features/trip_planning/presentation/trip_map.dart';

String _item(String id, double km, {String media = '[]', bool point = true}) =>
    '{"listingId":"$id","title":"Service $id","listingType":"Food",'
    '"categoryName":"Food","categorySlug":"food","businessName":"Biz",'
    '${point ? '"latitude":7.29,"longitude":80.63,' : ''}'
    '"imageMediaId":null,"mediaIds":$media,"distanceKm":$km,'
    '"updatedAt":"2026-12-09T00:00:00Z"}';

String _page(List<String> items) =>
    '{"items":[${items.join(',')}],"page":1,"pageSize":10,"total":${items.length}}';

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

MapStop _stop(double lat, double lng) =>
    MapStop(label: 'p', latitude: lat, longitude: lng);

void main() {
  test('nearby search sends the point and reads photos and distance', () async {
    final transport = _Transport(
      (_) => ApiResponse(
        statusCode: 200,
        body: _page([_item('a', 0.71, media: '["m1","m2"]')]),
      ),
    );

    final page = await _repo(
      transport,
    ).listings(latitude: 7.29, longitude: 80.63, radiusKm: 3);

    final query = transport.requests.single.uri.queryParameters;
    expect(query['latitude'], '7.29');
    expect(query['longitude'], '80.63');
    expect(query['radiusKm'], '3.0');
    final listing = page.items.single;
    expect(listing.images, ['m1', 'm2']);
    expect(listing.distanceLabel, '710 m');
  });

  test('a plain search sends no point', () async {
    final transport = _Transport(
      (_) => ApiResponse(statusCode: 200, body: _page([])),
    );
    await _repo(transport).listings(radiusKm: 3);
    expect(
      transport.requests.single.uri.queryParameters.keys,
      isNot(contains('radiusKm')),
    );
  });

  test('older servers without mediaIds still show the first image', () {
    const listing = LocalLensListing(
      id: 'x',
      title: 't',
      description: null,
      listingType: '',
      categoryName: 'Food',
      categorySlug: 'food',
      businessName: 'b',
      locationLabel: null,
      priceMin: null,
      priceMax: null,
      currencyCode: null,
      imageMediaId: 'only',
      distanceKm: 4.71,
    );
    expect(listing.images, ['only']);
    expect(listing.distanceLabel, '4.7 km');
  });

  test(
    'trip services: once each at nearest distance, sorted, failures skipped',
    () async {
      final transport = _Transport((request) {
        final lat = request.uri.queryParameters['latitude'];
        return switch (lat) {
          '7.0' => ApiResponse(
            statusCode: 200,
            body: _page([_item('shared', 2.5), _item('far', 2.9)]),
          ),
          '7.1' => ApiResponse(
            statusCode: 200,
            body: _page([
              _item('shared', 0.4),
              _item('nopoint', 0.1, point: false),
            ]),
          ),
          _ => ApiResponse(statusCode: 500, body: '{}'),
        };
      });

      final services = await nearbyServices(_repo(transport), [
        _stop(7.0, 80.0),
        _stop(7.1, 80.0),
        _stop(7.0001, 80.0001), // same place as the first: not searched again
        _stop(7.2, 80.0), // this search fails
      ]);

      expect(transport.requests.length, 3);
      expect(services.map((s) => s.id), ['shared', 'far']);
      expect(services.first.distanceKm, 0.4);
    },
  );

  test('an older server that ignores the point shows nothing', () async {
    final transport = _Transport(
      (_) => ApiResponse(
        statusCode: 200,
        body:
            '{"items":[{"listingId":"x","title":"t","latitude":7.0,"longitude":80.0}],'
            '"page":1,"pageSize":10,"total":1}',
      ),
    );
    expect(await nearbyServices(_repo(transport), [_stop(7, 80)]), isEmpty);
  });

  test('at most eight trip places are searched', () async {
    final transport = _Transport(
      (_) => ApiResponse(statusCode: 200, body: _page([])),
    );
    await nearbyServices(_repo(transport), [
      for (var i = 0; i < 12; i++) _stop(7 + i / 10, 80),
    ]);
    expect(transport.requests.length, maxSearchedStops);
  });
}
