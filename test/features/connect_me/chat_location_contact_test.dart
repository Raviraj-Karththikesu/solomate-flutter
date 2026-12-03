import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';

final class _Server implements ApiTransport {
  final bodies = <Map<String, Object?>>[];

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final body = jsonDecode(request.body!) as Map<String, Object?>;
    bodies.add(body);
    final kind = body['kind'];

    return ApiResponse(
      statusCode: 200,
      body: jsonEncode({
        'messageId': 'm1',
        'connectionId': body['connectionId'],
        'senderId': 'me',
        'clientMessageId': body['clientMessageId'],
        'sequence': 1,
        'kind': kind,
        'text': null,
        'attachments': <Object>[],
        'location': body['location'],
        'contact': body['contact'],
        'sentAt': '2026-12-02T10:00:00Z',
        'isDeleted': false,
        'isForwarded': false,
        'version': 'AAAAAAAAAAE=',
      }),
    );
  }
}

ConnectMeApiRepository _repo(_Server server) => ConnectMeApiRepository(
  ApiClient(config: ApiConfig('https://localhost:7120'), transport: server),
);

void main() {
  test(
    'a location pin is sent once-off with its coordinates and parsed back',
    () async {
      final server = _Server();

      final message = await _repo(server).sendLocation(
        connectionId: 'c1',
        latitude: 6.9271,
        longitude: 79.8612,
        label: 'My location',
        clientMessageId: 'fixed-id',
      );

      expect(server.bodies.single['kind'], 'Location');
      expect(server.bodies.single['clientMessageId'], 'fixed-id');
      expect(message.hasLocation, isTrue);
      expect(message.latitude, 6.9271);
      expect(message.longitude, 79.8612);
      expect(message.locationLabel, 'My location');
    },
  );

  test(
    'retrying with the same client id reuses it (no duplicate message)',
    () async {
      final server = _Server();
      final repo = _repo(server);

      await repo.sendLocation(
        connectionId: 'c1',
        latitude: 1,
        longitude: 2,
        clientMessageId: 'same',
      );
      await repo.sendLocation(
        connectionId: 'c1',
        latitude: 1,
        longitude: 2,
        clientMessageId: 'same',
      );

      expect(server.bodies.map((b) => b['clientMessageId']).toSet(), {'same'});
    },
  );

  test('a contact card carries name and phone', () async {
    final server = _Server();

    final message = await _repo(server).sendContact(
      connectionId: 'c1',
      displayName: ' Nimali Silva ',
      phoneNumber: '+94 77 123 4567',
    );

    expect(message.contactName, 'Nimali Silva');
    expect(message.contactPhone, '+94 77 123 4567');
    expect(message.hasLocation, isFalse);
  });
}
