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
    if (request.uri.path.endsWith('/shared-trip/1')) {
      return const ApiResponse(statusCode: 200, body: '{"places":[{"attractionId":"a","name":"Fort","placeId":"ChIJabc","attributions":[]}]}');
    }
    return const ApiResponse(statusCode: 200, body: '{"messageId":"m","connectionId":"c","senderId":"s","sequence":1,"kind":"TripShare","tripShare":{"tripId":"t","title":"My trip","districtName":"Jaffna","startDate":"2026-12-10","endDate":"2026-12-11","placeCount":1,"days":[{"dayNumber":1,"date":"2026-12-10","places":[{"attractionId":"a","name":"Google Maps place reference","visitMinutes":45,"plannedArrivalUtc":"2026-12-10T03:30:00Z"}]},{"dayNumber":2,"date":"2026-12-11","places":[]}]}}');
  }
}
void main() {
  test('share sends only trip id and decodes the full saved itinerary', () async {
    final transport = _Transport();
    final repo = ConnectMeApiRepository(ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport));
    final message = await repo.sendTripShare(connectionId: 'c', tripId: 't', clientMessageId: 'id');
    expect(jsonDecode(transport.requests.single.body!), {'connectionId':'c','clientMessageId':'id','kind':'TripShare','tripId':'t','attachmentIds':[]});
    expect(message.sharedTrip!.days.length, 2);
    expect(message.sharedTrip!.days.first.places.single.visitMinutes, 45);
    expect(message.sharedTrip!.days.last.places, isEmpty);
    expect(message.preview, 'Shared a trip plan');
    final details = await repo.sharedTripPlaceDetails('c', 1);
    expect(details['a']!.name, 'Fort');
    expect(transport.requests.last.uri.path, '/api/v1/connect-me/chat/connections/c/shared-trip/1');
  });
  test('share only saved, active or completed trips', () {
    for (final status in ['Saved','Active','InProgress','Completed']) { expect(SharedTrip.canShare(status), isTrue); }
    for (final status in ['Draft','Cancelled','Unknown']) { expect(SharedTrip.canShare(status), isFalse); }
  });
}
