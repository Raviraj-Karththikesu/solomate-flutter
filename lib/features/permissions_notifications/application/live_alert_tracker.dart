import '../infrastructure/notifications_api_repository.dart';

/// Tracks verified, live feature events independently of persisted inbox IDs.
/// These IDs must never be passed to markRead or target on the inbox API.
final class LiveAlertTracker {
  final Map<String, Set<String>> _seen = {};

  List<NotificationItem> observe(
    String category, List<NotificationItem> items, {
    required bool allowed,
    bool showInitial = false,
    bool suppress = false,
  }) {
    final first = !_seen.containsKey(category);
    final seen = _seen.putIfAbsent(category, () => <String>{});
    final fresh = <NotificationItem>[];
    for (final item in items) {
      if (!seen.add(item.id)) continue;
      if (allowed && !suppress && (!first || showInitial)) fresh.add(item);
    }
    fresh.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return fresh.take(3).toList(growable: false);
  }

  static bool isLive(NotificationItem item) => item.id.startsWith('live:');

  // Known server summary strings are also the app's localization keys.
  // Prefer the live source for these three specific event types, but retain
  // persisted acceptance/completion/cancellation and all other notifications.
  // If a live feed fails, the inbox remains a fallback.
  static bool coveredByLiveFeed(NotificationItem item, Set<String> healthy) {
    final category = item.category.toLowerCase();
    if (!healthy.contains(category)) return false;
    final summary = item.summary.trim().toLowerCase();
    return switch (category) {
      'help_me' => summary == 'a traveler nearby needs help.',
      'connect_me' => summary == 'you have a new connection request.',
      'chat' => summary == 'you have a new message.',
      _ => false,
    };
  }
}
