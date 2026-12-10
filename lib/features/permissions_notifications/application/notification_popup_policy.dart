import '../infrastructure/notifications_api_repository.dart';

/// Foreground notification policy. The first successful inbox snapshot seeds
/// the session: old unread history remains in the inbox without a popup storm.
/// IDs are consumed even when alerts are disabled or the inbox is open.
final class NotificationPopupPolicy {
  bool _seeded = false;
  final Set<String> _seen = {};
  DateTime? _watermark;

  List<NotificationItem> observe(
    NotificationPage page,
    NotificationPreferences? prefs, {
    bool suppress = false,
  }) {
    final wasSeeded = _seeded;
    _seeded = true;
    final previousWatermark = _watermark;
    final result = <NotificationItem>[];
    for (final item in page.items) {
      final time = item.createdAt.toUtc();
      final fresh = _seen.add(item.id);
      if (_watermark == null || time.isAfter(_watermark!)) _watermark = time;
      if (!wasSeeded || !fresh || !item.isUnread || suppress ||
          (previousWatermark != null && time.isBefore(previousWatermark)) ||
          !allows(item.category, prefs)) continue;
      result.add(item);
    }
    // Keep only the latest few foreground alerts; every event stays in inbox.
    result.sort((a, b) {
      final priority = _priority(b).compareTo(_priority(a));
      return priority != 0 ? priority : b.createdAt.compareTo(a.createdAt);
    });
    return result.take(3).toList(growable: false);
  }

  static int _priority(NotificationItem item) =>
      item.category.toLowerCase() == 'help_me' ? 1 : 0;

  static bool allows(String category, NotificationPreferences? prefs) {
    if (prefs == null || !prefs.pushEnabled) return false;
    return switch (category.toLowerCase()) {
      'help_me' => prefs.helpMePush,
      'connect_me' => prefs.connectMePush,
      'chat' => prefs.chatPush,
      _ => false,
    };
  }

  static bool isConversation(String type) =>
      const {'conversation', 'message', 'chat'}.contains(type.toLowerCase());
}
