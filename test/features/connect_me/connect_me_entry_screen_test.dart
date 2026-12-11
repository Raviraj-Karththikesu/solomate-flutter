import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';
import 'package:solomate_flutter/features/connect_me/presentation/connect_me_entry_screen.dart';
import 'package:solomate_flutter/features/connect_me/presentation/connect_me_messages_page.dart';
import 'package:solomate_flutter/features/connect_me/presentation/views/chat_conversation_screen.dart';

const _me = '11111111-1111-4111-8111-111111111111';

class _Server implements ApiTransport {
  _Server({this.archived = false, this.blocked = false});
  final bool archived;
  final bool blocked;
  final calls = <String>[];

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final path = request.uri.path;
    calls.add(path);
    Object body = <String, Object?>{};
    if (path.endsWith('/chat/inbox')) {
      final isArchived = request.uri.queryParameters['IsArchived'] == 'true';
      body = {'conversations': [
        if (isArchived == archived) {
          'connectionId': 'c1', 'travelerId': 'other',
          'fullName': 'Other traveler', 'unreadCount': 1,
          'isPinned': false, 'isMuted': false, 'isArchived': archived,
          'markedUnread': false, 'isBlocked': blocked, 'version': '',
        },
      ]};
    } else if (path.endsWith('/travelers/other')) {
      body = {'userId': 'other', 'fullName': 'Other traveler',
        'country': 'LK', 'emailVerified': true, 'interests': <String>[],
        'connectionStatus': 'Connected'};
    } else if (path.endsWith('/travelers')) {
      body = {'travelers': [], 'hasMore': false};
    } else if (path.endsWith('/requests') || path.endsWith('/connections') ||
        path.endsWith('/blocks')) {
      body = [];
    } else if (path.endsWith('/connections/c1/messages')) {
      body = {'messages': [
        {'messageId': 'm1', 'connectionId': 'c1', 'senderId': 'other',
          'sequence': 1, 'kind': 'Text', 'text': 'Incoming hello',
          'sentAt': '2026-12-07T01:00:00Z', 'isDeleted': false,
          'isForwarded': false, 'version': ''},
      ]};
    } else if (path.endsWith('/discovery-preferences')) {
      body = {'discoveryEnabled': true, 'showOnlineStatus': true,
        'nearMeEnabled': false};
    }
    return ApiResponse(statusCode: 200, body: jsonEncode(body));
  }
}

SessionStore _session() {
  final session = SessionStore();
  final now = DateTime.now().toUtc();
  final grant = SessionGrant(
    identity: const TravelerIdentity(userId: _me, fullName: 'Me',
      email: 'test@example.invalid', role: SoloRoles.traveler,
      isEmailVerified: true),
    accessToken: 'test-access', refreshToken: 'test-refresh',
    accessTokenExpiresAt: now.add(const Duration(hours: 1)),
    refreshTokenExpiresAt: now.add(const Duration(days: 1)),
  );
  expect(session.acceptAuthentication(session.beginAuthentication(), grant), isTrue);
  return session;
}

Future<void> _open(WidgetTester tester, _Server server, SessionStore session,
    String? id) async {
  tester.view.physicalSize = const Size(500, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = ConnectMeApiRepository(ApiClient(
    config: ApiConfig('https://localhost:7120'), transport: server));
  await tester.pumpWidget(MaterialApp(home: ConnectMeEntryScreen(
    repository: repo, session: session, myUserId: _me, connectionId: id)));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final archived in [false, true]) {
    testWidgets('notification opens the existing live chat (archived=$archived)',
        (tester) async {
      final server = _Server(archived: archived);
      final session = _session();
      await _open(tester, server, session, 'c1');
      expect(find.byType(ChatConversationScreen), findsOneWidget);
      expect(find.text('Incoming hello'), findsWidgets);
      expect(server.calls.any((p) => p.endsWith('/connections/c1/messages')), isTrue);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    });
  }
  testWidgets('unknown or blocked notification target cannot open a chat',
      (tester) async {
    for (final blocked in [false, true]) {
      final server = _Server(blocked: blocked);
      final session = _session();
      await _open(tester, server, session, blocked ? 'c1' : 'missing');
      expect(find.byType(ChatConversationScreen), findsNothing);
      expect(find.text('This conversation is no longer available.'), findsWidgets);
      expect(server.calls.any((p) => p.endsWith('/connections/c1/messages')), isFalse);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    }
  });
  testWidgets('Home Messages opens the existing inbox', (tester) async {
    final session = _session();
    await _open(tester, _Server(), session, null);
    expect(find.byType(ConnectMeMessagesPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    session.dispose();
  });
}
