import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/conversation.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/chat_message.dart';

void main() {
  final traveler = Traveler(
    id: 'traveler-test-id',
    displayName: 'Test Traveler',
  );

  group('Conversation', () {
    test('preserves conversation data', () {
      final time = DateTime.utc(2026, 12, 1);

      final conversation = Conversation(
        id: 'conversation-test-id',
        traveler: traveler,
        lastMessage: 'Test message',
        lastMessageAt: time,
        unreadCount: 2,
        isMuted: true,
      );

      expect(conversation.id, 'conversation-test-id');
      expect(conversation.traveler, same(traveler));
      expect(conversation.lastMessage, 'Test message');
      expect(conversation.lastMessageAt, time);
      expect(conversation.unreadCount, 2);
      expect(conversation.hasUnreadMessages, isTrue);
      expect(conversation.isMuted, isTrue);
    });

    test('empty conversation does not fabricate details', () {
      final conversation = Conversation(
        id: 'conversation-test-id',
        traveler: traveler,
      );

      expect(conversation.lastMessage, isNull);
      expect(conversation.lastMessageAt, isNull);
      expect(conversation.unreadCount, 0);
      expect(conversation.hasUnreadMessages, isFalse);
      expect(conversation.isMuted, isNull);
    });

    test('rejects negative unread counts', () {
      expect(
        () => Conversation(
          id: 'conversation-test-id',
          traveler: traveler,
          unreadCount: -1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('ChatMessage', () {
    ChatMessage message({
      ChatMessageDeliveryStatus status = ChatMessageDeliveryStatus.unknown,
    }) {
      return ChatMessage(
        id: 'message-test-id',
        conversationId: 'conversation-test-id',
        senderId: 'sender-test-id',
        type: ChatMessageType.text,
        text: 'Test message',
        deliveryStatus: status,
      );
    }

    test('preserves message identity and text', () {
      final item = message();

      expect(item.id, 'message-test-id');
      expect(item.conversationId, 'conversation-test-id');
      expect(item.senderId, 'sender-test-id');
      expect(item.type, ChatMessageType.text);
      expect(item.text, 'Test message');
    });

    test('determines outgoing messages by sender identity', () {
      final item = message();

      expect(item.isOutgoingFor('sender-test-id'), isTrue);

      expect(item.isOutgoingFor('another-traveler-id'), isFalse);
    });

    test('unknown status does not fabricate delivery', () {
      final item = message();

      expect(item.createdAt, isNull);
      expect(item.isDelivered, isFalse);
      expect(item.isRead, isFalse);
    });

    test('sent does not mean delivered or read', () {
      final item = message(status: ChatMessageDeliveryStatus.sent);

      expect(item.isDelivered, isFalse);
      expect(item.isRead, isFalse);
    });

    test('delivered does not mean read', () {
      final item = message(status: ChatMessageDeliveryStatus.delivered);

      expect(item.isDelivered, isTrue);
      expect(item.isRead, isFalse);
    });

    test('read implies delivered', () {
      final item = message(status: ChatMessageDeliveryStatus.read);

      expect(item.isDelivered, isTrue);
      expect(item.isRead, isTrue);
    });

    test('failed and pending messages are not delivered', () {
      for (final status in [
        ChatMessageDeliveryStatus.failed,
        ChatMessageDeliveryStatus.pending,
      ]) {
        final item = message(status: status);

        expect(item.isDelivered, isFalse);
        expect(item.isRead, isFalse);
      }
    });
  });
}
