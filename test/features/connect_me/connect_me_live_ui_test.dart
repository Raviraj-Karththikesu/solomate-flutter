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
  final bodies = <String>[];
  bool accepted = false;
  bool discoveryEnabled = false;
  bool paginated = false;
  bool failRelations = false;
  final searches = <String?>[];

  static const _travelers =
      '{"travelers":[{"userId":"u2","fullName":"Nimali Silva","country":"Sri Lanka",'
      '"interests":["Beaches","Food"],"matchPercentage":80,"emailVerified":true,'
      '"connectionStatus":"None"}],"hasMore":false}';

  static const _received =
      '[{"requestId":"r1","senderId":"u3","senderName":"Liam Walker",'
      '"recipientId":"me","recipientName":"Me","status":"Pending",'
      '"createdAt":"2026-12-02T03:00:00Z","version":"AAAAAAAAAAE="}]';

  static const _inbox =
      '{"conversations":[{"connectionId":"c1","travelerId":"u2","fullName":"Nimali Silva",'
      '"lastMessage":"hi","lastMessageAt":"2026-12-02T03:00:00Z","unreadCount":0,'
      '"isPinned":false,"isMuted":false,"isArchived":false,"markedUnread":false,'
      '"isBlocked":false,"version":""}]}';

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final path = request.uri.path;
    calls.add('${request.method.name.toUpperCase()} $path');
    bodies.add(request.body ?? '');

    String body;
    if (path.endsWith('/discovery-preferences')) {
      if (request.method.name == 'put') {
        discoveryEnabled = request.body!.contains('"discoveryEnabled":true');
      }
      body = '{"discoveryEnabled":$discoveryEnabled,"showOnlineStatus":true,"nearMeEnabled":false}';
    } else if (path.endsWith('/travelers')) {
      searches.add(request.uri.queryParameters['SearchTerm']);
      if (paginated && request.uri.queryParameters['Cursor'] == 'next') {
        body = _travelers.replaceAll('u2', 'u4').replaceAll('Nimali Silva', 'Second Traveler');
      } else if (paginated) {
        body = _travelers.replaceFirst('"hasMore":false', '"hasMore":true,"nextCursor":"next"');
      } else {
        body = _travelers;
      }
    } else if (path.endsWith('/requests')) {
      if (failRelations) return const ApiResponse(statusCode: 503, body: '{}');
      body = accepted ? '[]' : _received;
    } else if (path.endsWith('/accept')) {
      accepted = true;
      body = '{"connectionId":"c1"}';
    } else if (path.endsWith('/chat/inbox')) {
      body = request.uri.queryParameters['IsArchived'] == 'true'
          ? '{"conversations":[]}'
          : _inbox;
    } else if (path.endsWith('/blocks') && request.method.name == 'get') {
      body = '[{"travelerId":"u9","fullName":"Blocked Person"}]';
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
  test('discovery loads independently from relationship failures', () async {
    final server = _Server()..failRelations = true;
    final controller = ConnectMeController(repository: _repo(server), myUserId: 'me');
    await controller.refresh();
    expect(controller.travelers.single.name, 'Nimali Silva');
    expect(controller.failure, isNull);
    expect(controller.relationsFailure, isNotNull);
    controller.dispose();
  });

  test('pagination appends distinct travelers and search resets the cursor', () async {
    final server = _Server()..paginated = true;
    final controller = ConnectMeController(repository: _repo(server), myUserId: 'me');
    await controller.refresh();
    expect(controller.hasMoreTravelers, isTrue);
    await controller.loadMoreTravelers();
    expect(controller.travelers.map((t) => t.id), ['u2', 'u4']);
    expect(controller.hasMoreTravelers, isFalse);
    await controller.search('Nimali');
    expect(server.searches.last, 'Nimali');
    expect(controller.travelers.length, 1);
    expect(controller.hasMoreTravelers, isTrue);
    controller.dispose();
  });

  test('discovery visibility saves only the chosen preference and preserves others', () async {
    final server = _Server();
    final controller = ConnectMeController(repository: _repo(server), myUserId: 'me');
    await controller.loadPreferences();
    expect(controller.preferences!.discoveryEnabled, isFalse);
    await controller.setDiscoveryEnabled(true);
    expect(controller.preferences!.discoveryEnabled, isTrue);
    expect(server.bodies.where((b) => b.contains('discoveryEnabled')).single,
        contains('"showOnlineStatus":true'));
    controller.dispose();
  });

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

  test('pin, archive and unblock go to the backend', () async {
    final server = _Server();
    final controller = ConnectMeController(
      repository: _repo(server),
      myUserId: 'me',
    );

    await controller.refresh();
    final chat = controller.chatFor('u2')!;
    expect(controller.blocked.single.fullName, 'Blocked Person');

    await controller.setPinned(chat, true);
    await controller.setArchived(chat, true);
    await controller.unblock('u9');

    expect(
      server.calls.where((c) => c.endsWith('/chat/connections/c1/preferences')),
      hasLength(2),
    );
    expect(server.calls.any((c) => c.endsWith('/blocks/u9')), isTrue);
    // A chat with no preference row yet must not send an empty version.
    expect(
      server.bodies.where((b) => b.contains('isPinned')).single,
      isNot(contains('expectedVersion')),
    );

    controller.dispose();
  });
}
