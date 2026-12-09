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
      '"kind":"Contact","contact":{"displayName":"Test Contact","phoneNumber":"+94000000000"}}');
  }
}

void main() {
  test('sends and decodes structured contact payload', () async {
    final transport = _Transport();
    final repo = ConnectMeApiRepository(ApiClient(
      config: ApiConfig('https://localhost:7120'), transport: transport));
    final message = await repo.sendContact(connectionId: 'c', contact:
      const ChatContact(displayName: 'Test Contact', phoneNumber: '+94000000000'));
    final body = jsonDecode(transport.requests.single.body!) as Map;
    expect(body['kind'], 'Contact');
    expect(body['attachmentIds'], isEmpty);
    expect(body['contact'], {'displayName':'Test Contact','phoneNumber':'+94000000000'});
    expect(message.contact!.displayName, 'Test Contact');
    expect(message.contact!.phoneNumber, '+94000000000');
    expect(message.preview, 'Shared a contact');
  });
  test('rejects missing or oversized contact details before sending', () async {
    final transport = _Transport();
    final repo = ConnectMeApiRepository(ApiClient(
      config: ApiConfig('https://localhost:7120'), transport: transport));
    for (final contact in [const ChatContact(displayName: ' ', phoneNumber: '123'),
      const ChatContact(displayName: 'Test', phoneNumber: ''),
      ChatContact(displayName: List.filled(101, 'a').join(), phoneNumber: '123')]) {
      await expectLater(repo.sendContact(connectionId: 'c', contact: contact), throwsArgumentError);
    }
    expect(transport.requests, isEmpty);
  });
}
