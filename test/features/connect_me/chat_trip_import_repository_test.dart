import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/domain/connect_models.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';

class _Transport implements ApiTransport {
  final requests = <ApiRequest>[];
  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);
    if (request.uri.path.endsWith('/save')) {
      return const ApiResponse(statusCode: 201, body: '{"tripId":"new-trip"}');
    }
    if (request.uri.path.endsWith('/shared-trip/1')) {
      return const ApiResponse(statusCode: 200, body: '{"places":[{"attractionId":"a","name":"Fort","placeId":"ChIJabc","attributions":[]}]}');
    }
    return const ApiResponse(statusCode: 200, body: '{"messageId":"m","connectionId":"c","senderId":"s","sequence":1,"kind":"TripShare","tripShare":{"tripId":"t","title":"My trip","districtName":"Jaffna","startDate":"2026-12-10","endDate":"2026-12-11","placeCount":1,"days":[{"dayNumber":1,"date":"2026-12-10","places":[{"attractionId":"a","name":"Google Maps place reference","visitMinutes":45,"plannedArrivalUtc":"2026-12-10T03:30:00Z"}]},{"dayNumber":2,"date":"2026-12-11","places":[]}]}}');
  }
}
void main() {
  test('save request references the received message, not an arbitrary trip owner', () async {
    final transport = _Transport();
    final repo = ConnectMeApiRepository(ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport));
    expect(await repo.saveSharedTrip('c', 42, '2026-12-10'), 'new-trip');
    final request = transport.requests.single;
    expect(request.uri.path, '/api/v1/connect-me/chat/connections/c/shared-trip/42/save');
    expect(jsonDecode(request.body!), {'startDate':'2026-12-10'});
  });
}
