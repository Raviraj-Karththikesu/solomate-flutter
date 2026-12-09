import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/domain/connect_models.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';
import 'package:solomate_flutter/features/connect_me/presentation/connect_me_controller.dart';
import 'package:solomate_flutter/features/connect_me/presentation/views/chat_conversation_screen.dart';
import 'package:solomate_flutter/features/connect_me/presentation/widgets/traveler_card.dart';

class _Transport implements ApiTransport {
  final calls = <ApiRequest>[];
  Map<String, Object?> message(
    String id,
    String sender,
    int seq,
    String text,
  ) => {
    'messageId': id,
    'connectionId': 'c1',
    'senderId': sender,
    'sequence': seq,
    'kind': 'Text',
    'text': text,
    'sentAt': '2026-12-07T01:00:00Z',
    'isDeleted': false,
    'isForwarded': false,
    'version': 'AAAAAAAAAAE=',
  };
  @override
  Future<ApiResponse> send(ApiRequest request) async {
    calls.add(request);
    final path = request.uri.path;
    Object body = <String, Object?>{};
    if (path.endsWith('/connections/c1/messages')) {
      body = {
        'messages': [
          message('m1', 'other', 1, 'Incoming hello'),
          message('m2', 'me', 2, 'Outgoing hello'),
        ],
      };
    } else if (path.endsWith('/chat/messages')) {
      body = message('m3', 'me', 3, 'Reply text');
    }
    return ApiResponse(statusCode: 200, body: jsonEncode(body));
  }
}

void main() {
  testWidgets('active chat supports long press, tap and authenticated reply', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final transport = _Transport();
    final repo = ConnectMeApiRepository(
      ApiClient(
        config: ApiConfig('https://localhost:7120'),
        transport: transport,
      ),
    );
    final controller = ConnectMeController(repository: repo, myUserId: 'me');
    controller.connections = [
      Connection(
        connectionId: 'c1',
        travelerId: 'other',
        fullName: 'Other traveler',
        connectedAt: DateTime.utc(2026, 12, 7),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: ConnectMeScope(
          controller: controller,
          child: const ChatConversationScreen(
            traveler: TravelerCardData(
              id: 'other',
              name: 'Other traveler',
              subtitle: 'Sri Lanka',
              interests: [],
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.longPress(find.text('Outgoing hello'));
    await tester.pumpAndSettle();
    expect(find.text('Edit message'), findsOneWidget);
    expect(find.text('Message info'), findsOneWidget);
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    expect(find.text('Replying to: Outgoing hello'), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel reply'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Incoming hello'));
    await tester.pumpAndSettle();
    expect(find.text('Edit message'), findsNothing);
    expect(find.text('Delete for me'), findsOneWidget);
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Reply text');
    await tester.pump();
    expect(find.byTooltip('Send message'), findsOneWidget);
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    final sent = transport.calls.singleWhere(
      (r) => r.uri.path.endsWith('/chat/messages'),
    );
    expect(jsonDecode(sent.body!)['replyToMessageId'], 'm1');
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
