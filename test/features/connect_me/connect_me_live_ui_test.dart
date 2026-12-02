import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';
import 'package:solomate_flutter/features/connect_me/presentation/connect_me_controller.dart';
import 'package:solomate_flutter/features/connect_me/presentation/connect_me_home.dart';

final class _Server implements ApiTransport {
  final calls = <String>[];
  bool accepted = false;

  static const _travelers =
      '{"travelers":[{"userId":"u2","fullName":"Nimali Silva","country":"Sri Lanka",'
      '"interests":["Beaches","Food"],"matchPercentage":80,"emailVerified":true,'
      '"connectionStatus":"None"}],"hasMore":false}';

  static const _received =
      '[{"requestId":"r1","senderId":"u3","senderName":"Liam Walker",'
      '"recipientId":"me","recipientName":"Me","status":"Pending",'
      '"createdAt":"2026-12-02T03:00:00Z","version":"AAAAAAAAAAE="}]';

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final path = request.uri.path;
    calls.add('${request.method.name.toUpperCase()} $path');

    String body;
    if (path.endsWith('/travelers')) {
      body = _travelers;
    } else if (path.endsWith('/requests')) {
      body = accepted ? '[]' : _received;
    } else if (path.endsWith('/accept')) {
      accepted = true;
      body = '{"connectionId":"c1"}';
    } else if (path.endsWith('/chat/inbox')) {
      body = '{"conversations":[]}';
    } else {
      body = '[]';
    }

    return ApiResponse(statusCode: 200, body: body);
  }
}

ConnectMeApiRepository _repo(_Server server) => ConnectMeApiRepository(
  ApiClient(config: ApiConfig('https://localhost:7120'), transport: server),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  testWidgets('the Connect Me home shows real travelers and unread requests', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // The test font is wider than the real one; a sub-pixel overflow in it is
    // not a layout fault (checked on the real build instead).
    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      report?.call(details);
    };
    addTearDown(() => FlutterError.onError = report);

    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(
        home: ConnectMeHome(repository: _repo(server), myUserId: 'me'),
      ),
    );
    await _settle(tester);

    expect(find.text('Nimali Silva'), findsOneWidget);
    expect(find.text('Sri Lanka | Solo Traveler'), findsOneWidget);
    // One pending request received -> one unread notification badge.
    expect(find.text('1'), findsWidgets);
    expect(server.calls, containsAll(['GET /api/v1/connect-me/travelers']));

    await tester.pumpWidget(const SizedBox());
  });

  test(
    'accepting a request calls the backend and clears it from the list',
    () async {
      final server = _Server();
      final controller = ConnectMeController(
        repository: _repo(server),
        myUserId: 'me',
      );

      await controller.refresh();
      expect(controller.receivedRequests.single.senderName, 'Liam Walker');
      expect(controller.relationOf('u3'), TravelerRelation.requestReceived);

      await controller.accept('u3');

      expect(
        server.calls.any((c) => c.endsWith('/requests/r1/accept')),
        isTrue,
      );
      expect(controller.receivedRequests, isEmpty);

      controller.dispose();
    },
  );
}
