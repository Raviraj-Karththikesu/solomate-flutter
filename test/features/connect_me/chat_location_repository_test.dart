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
    return const ApiResponse(statusCode: 200, body:
      '{"messageId":"m","connectionId":"c","senderId":"s","sequence":1,'
      '"kind":"Location","location":{"latitude":9.66,"longitude":80.01,'
      '"label":"Approximate location"}}');
  }
}

void main() {
  test('location message uses structured payload and a safe Maps URL', () async {
    final transport = _Transport();
    final repo = ConnectMeApiRepository(ApiClient(
      config: ApiConfig('https://localhost:7120'), transport: transport));
    final message = await repo.sendLocation(connectionId: 'c', location:
      const ChatLocation(latitude: 9.66, longitude: 80.01, label: 'Approximate location'));
    final body = jsonDecode(transport.requests.single.body!) as Map;
    expect(body['kind'], 'Location');
    expect(body['attachmentIds'], isEmpty);
    expect(body['location'], {'latitude':9.66,'longitude':80.01,'label':'Approximate location'});
    expect(message.location!.latitude, 9.66);
    expect(message.location!.mapsUri.host, 'www.google.com');
    expect(message.location!.mapsUri.queryParameters['query'], '9.66,80.01');
    expect(message.preview, 'Shared a location');
  });
  test('reject invalid coordinates before making a request', () async {
    final transport = _Transport();
    final repo = ConnectMeApiRepository(ApiClient(
      config: ApiConfig('https://localhost:7120'), transport: transport));
    await expectLater(repo.sendLocation(connectionId: 'c', location:
      const ChatLocation(latitude: 91, longitude: 80)), throwsArgumentError);
    expect(transport.requests, isEmpty);
  });
}
