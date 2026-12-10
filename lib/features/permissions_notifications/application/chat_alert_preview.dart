import '../../connect_me/domain/connect_models.dart';
import '../infrastructure/notifications_api_repository.dart';

/// A transient, foreground-only preview. Never persist or log message text.
final class ChatAlertPreview {
  const ChatAlertPreview({required this.sender, required this.body,
    required this.isLabel});
  final String sender;
  final String body;
  final bool isLabel;

  static String? connectionId(NotificationItem item) {
    const prefix = 'live:chat:';
    if (item.category != 'chat' || !item.id.startsWith(prefix)) return null;
    final separator = item.id.lastIndexOf(':');
    if (separator <= prefix.length ||
        int.tryParse(item.id.substring(separator + 1)) !=
            item.createdAt.millisecondsSinceEpoch) return null;
    return item.id.substring(prefix.length, separator);
  }

  static bool eligible(ChatConversation chat) => chat.unreadCount > 0 &&
      !chat.isMuted && !chat.isBlocked && !chat.isArchived;

  /// The inbox's lastMessage may be the current user's own reply. Only
  /// display a message whose sender, conversation and timestamp are verified.
  static ChatAlertPreview? resolve({required NotificationItem item,
    required ChatConversation chat, required String myUserId,
    required Iterable<ChatMessage> messages}) {
    if (myUserId.isEmpty || chat.travelerId.isEmpty ||
        chat.travelerId == myUserId || !eligible(chat) ||
        connectionId(item) != chat.connectionId ||
        chat.lastMessageAt?.millisecondsSinceEpoch !=
            item.createdAt.millisecondsSinceEpoch) return null;
    final matches = messages.where((message) =>
        message.connectionId == chat.connectionId &&
        message.sentAt.millisecondsSinceEpoch ==
            item.createdAt.millisecondsSinceEpoch).toList();
    // Avoid ambiguity if two messages share a timestamp.
    if (matches.length != 1) return null;
    final message = matches.single;
    if (message.senderId != chat.travelerId || message.senderId == myUserId ||
        message.isDeleted || message.readAt != null) return null;
    final isText = message.kind == 'Text';
    final body = isText ? (message.text ?? '').trim() : switch (message.kind) {
      'Image' => 'Photo',
      'Pdf' => 'Document',
      'Location' => 'Shared a location',
      'Contact' => 'Shared a contact',
      'TripShare' => 'Shared a trip plan',
      _ => '',
    };
    if (body.isEmpty || chat.fullName.trim().isEmpty) return null;
    return ChatAlertPreview(sender: chat.fullName.trim(), body: body,
      isLabel: !isText);
  }
}
