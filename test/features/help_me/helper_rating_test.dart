import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/help_me/infrastructure/help_me_api_repository.dart';

final class _Server implements ApiTransport {
  _Server(this.status, this.body);

  final int status;
  final Object? body;
  String? path;

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    path = request.uri.path;
    return ApiResponse(statusCode: status, body: jsonEncode(body));
  }
}

HelpMeApiRepository _repo(_Server server) => HelpMeApiRepository(
  ApiClient(config: ApiConfig('https://localhost:7120'), transport: server),
);

void main() {
  test('reads the average rating with one decimal place', () async {
    final server = _Server(200, {'averageStars': 4.5, 'ratingCount': 2});
    final rating = await _repo(server).ratingSummary();

    expect(server.path, endsWith('/v1/helpers/rating-summary'));
    expect(rating!.hasRating, isTrue);
    expect(rating.label, '4.5');
    expect(rating.ratingCount, 2);
  });

  test('no ratings yet shows a dash', () async {
    final rating = await _repo(_Server(200, {'averageStars': null, 'ratingCount': 0})).ratingSummary();

    expect(rating!.hasRating, isFalse);
    expect(rating.label, '–');
  });

  test('an older server without the endpoint is not an error', () async {
    final rating = await _repo(_Server(404, {'code': 'NOT_FOUND'})).ratingSummary();

    expect(rating, isNull);
  });
}
