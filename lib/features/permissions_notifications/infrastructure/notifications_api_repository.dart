import '../../../core/network/api_client.dart';
import '../../../core/network/api_transport.dart';
import '../../../shared/api/json_reader.dart';

/// One inbox row. The summary is generic by design: no private content.
final class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.category,
    required this.summary,
    required this.createdAt,
    this.readAt,
  });

  final String id;
  final String category;
  final String summary;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isUnread => readAt == null;
}

final class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.unreadCount,
    this.nextCursor,
    this.readAllBoundary,
  });

  final List<NotificationItem> items;
  final int unreadCount;
  final String? nextCursor;
  final String? readAllBoundary;
}

final class NotificationPreferences {
  const NotificationPreferences({
    required this.pushEnabled,
    required this.connectMePush,
    required this.chatPush,
    required this.helpMePush,
    required this.version,
  });

  final bool pushEnabled;
  final bool connectMePush;
  final bool chatPush;
  final bool helpMePush;
  final int version;

  NotificationPreferences copyWith({
    bool? pushEnabled,
    bool? connectMePush,
    bool? chatPush,
    bool? helpMePush,
  }) => NotificationPreferences(
    pushEnabled: pushEnabled ?? this.pushEnabled,
    connectMePush: connectMePush ?? this.connectMePush,
    chatPush: chatPush ?? this.chatPush,
    helpMePush: helpMePush ?? this.helpMePush,
    version: version,
  );
}

final class NotificationTarget {
  const NotificationTarget({
    required this.targetType,
    required this.available,
    this.targetId,
  });

  final String targetType;
  final String? targetId;
  final bool available;
}

/// Notifications (Task 07) over the shared protected [ApiClient].
final class NotificationsApiRepository {
  const NotificationsApiRepository(this._api);

  final ApiClient _api;

  static const _base = ['v1', 'me'];

  Future<NotificationPage> inbox({bool unreadOnly = false, String? cursor}) async {
    final json = Json.map(
      await _api.request(
        ApiMethod.get,
        [..._base, 'notifications'],
        query: {'limit': '50', 'filter': unreadOnly ? 'unread' : 'all', if (cursor != null) 'cursor': cursor},
      ),
    );

    return NotificationPage(
      unreadCount: Json.integer(json, 'unreadCount'),
      nextCursor: Json.stringOrNull(json, 'nextCursor'),
      readAllBoundary: Json.stringOrNull(json, 'readAllBoundary'),
      items: Json.listOf(json['items'], (item) {
        return NotificationItem(
          id: Json.string(item, 'id'),
          category: Json.text(item, 'category'),
          summary: Json.text(item, 'summary'),
          createdAt: Json.date(item, 'createdAt') ?? DateTime.now(),
          readAt: Json.date(item, 'readAt'),
        );
      }),
    );
  }

  Future<int> unreadCount() async =>
      (await inbox(unreadOnly: true)).unreadCount;

  Future<void> markRead(String id) async {
    await _api.request(ApiMethod.patch, [
      ..._base,
      'notifications',
      id,
      'read',
    ]);
  }

  Future<void> markAllRead(String boundary) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'notifications', 'read-all'],
      body: {'readAllBoundary': boundary},
    );
  }

  Future<NotificationTarget> target(String id) async {
    final json = Json.map(
      await _api.request(ApiMethod.get, [
        ..._base,
        'notifications',
        id,
        'target',
      ]),
    );

    return NotificationTarget(
      targetType: Json.text(json, 'targetType'),
      targetId: Json.stringOrNull(json, 'targetId'),
      available: Json.boolean(json, 'available'),
    );
  }

  Future<NotificationPreferences> preferences() async => _prefs(
    await _api.request(ApiMethod.get, [..._base, 'notification-preferences']),
  );

  Future<NotificationPreferences> savePreferences(
    NotificationPreferences value,
  ) async {
    return _prefs(
      await _api.request(
        ApiMethod.put,
        [..._base, 'notification-preferences'],
        body: {
          'pushEnabled': value.pushEnabled,
          'connectMePush': value.connectMePush,
          'chatPush': value.chatPush,
          'helpMePush': value.helpMePush,
          'version': value.version,
        },
      ),
    );
  }

  static NotificationPreferences _prefs(Object? body) {
    final json = Json.map(body);

    return NotificationPreferences(
      pushEnabled: Json.boolean(json, 'pushEnabled'),
      connectMePush: Json.boolean(json, 'connectMePush'),
      chatPush: Json.boolean(json, 'chatPush'),
      helpMePush: Json.boolean(json, 'helpMePush'),
      version: Json.integer(json, 'version'),
    );
  }
}
