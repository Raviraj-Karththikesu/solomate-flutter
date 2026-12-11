import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/connect_me/domain/connect_models.dart';
import 'package:solomate_flutter/features/permissions_notifications/application/chat_alert_preview.dart';
import 'package:solomate_flutter/features/permissions_notifications/infrastructure/notifications_api_repository.dart';

final stamp = DateTime.utc(2026, 12, 10, 12);
final item = NotificationItem(id: 'live:chat:c:${stamp.millisecondsSinceEpoch}',
  category: 'chat', summary: 'You have a new message.', createdAt: stamp);
ChatConversation chat({bool muted = false, bool blocked = false,
  bool archived = false, int unread = 1}) => ChatConversation(
    connectionId: 'c', travelerId: 'other', fullName: 'Team Traveler',
    unreadCount: unread, isPinned: false, isMuted: muted, isArchived: archived,
    markedUnread: false, isBlocked: blocked, version: '1', lastMessageAt: stamp);
ChatMessage message({String sender = 'other', String kind = 'Text',
  bool deleted = false, DateTime? readAt, DateTime? sentAt}) => ChatMessage(
    messageId: 'm', connectionId: 'c', senderId: sender, sequence: 1,
    kind: kind, sentAt: sentAt ?? stamp, isDeleted: deleted,
    isForwarded: false, version: '1', text: 'Hello there', readAt: readAt);
ChatAlertPreview? resolve(ChatConversation c, List<ChatMessage> messages) =>
    ChatAlertPreview.resolve(item: item, chat: c, myUserId: 'me', messages: messages);
void main() {
  test('verified sender and actual text', () {
    final preview = resolve(chat(), [message()]);
    expect(preview?.sender, 'Team Traveler');
    expect(preview?.body, 'Hello there');
    expect(preview?.isLabel, isFalse);
    expect(ChatAlertPreview.connectionId(item), 'c');
  });
  test('self, read, deleted, old, and ambiguous messages remain generic', () {
    expect(resolve(chat(), [message(sender: 'me')]), isNull);
    expect(resolve(chat(), [message(readAt: stamp)]), isNull);
    expect(resolve(chat(), [message(deleted: true)]), isNull);
    expect(resolve(chat(), [message(sentAt: stamp.subtract(const Duration(seconds: 1)))]), isNull);
    expect(resolve(chat(), [message(), message(sender: 'me')]), isNull);
  });
  test('muted, blocked, archived, and read chats do not expose content', () {
    for (final c in [chat(muted: true), chat(blocked: true), chat(archived: true), chat(unread: 0)]) {
      expect(resolve(c, [message()]), isNull);
    }
  });
  test('attachments and sensitive shares use generic type labels', () {
    expect(resolve(chat(), [message(kind: 'Image')])?.body, 'Photo');
    expect(resolve(chat(), [message(kind: 'Pdf')])?.body, 'Document');
    expect(resolve(chat(), [message(kind: 'Location')])?.body, 'Shared a location');
    expect(resolve(chat(), [message(kind: 'Contact')])?.body, 'Shared a contact');
    expect(resolve(chat(), [message(kind: 'Unknown')]), isNull);
  });
}
