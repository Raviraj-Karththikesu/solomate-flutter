import 'traveler.dart';

class Conversation {
  Conversation({
    required this.id,
    required this.traveler,
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.isMuted,
  }) {
    if (unreadCount < 0) {
      throw ArgumentError.value(
        unreadCount,
        'unreadCount',
        'Unread count cannot be negative.',
      );
    }
  }

  final String id;
  final Traveler traveler;

  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool? isMuted;

  bool get hasUnreadMessages => unreadCount > 0;
}
