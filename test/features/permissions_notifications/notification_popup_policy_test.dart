import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/permissions_notifications/application/notification_popup_policy.dart';
import 'package:solomate_flutter/features/permissions_notifications/infrastructure/notifications_api_repository.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

const enabled = NotificationPreferences(pushEnabled: true, connectMePush: true,
    chatPush: true, helpMePush: true, version: 1);
NotificationItem item(String id, int minute, {String category = 'chat', bool read = false}) =>
  NotificationItem(id: id, category: category, summary: 'You have a new message.',
    createdAt: DateTime.utc(2026, 12, 10, 0, minute),
    readAt: read ? DateTime.utc(2026, 12, 10, 1) : null);
NotificationPage page(List<NotificationItem> items) => NotificationPage(items: items, unreadCount: items.length);
void main() {
  test('initial snapshot is silent; later unread events appear once', () {
    final policy = NotificationPopupPolicy();
    expect(policy.observe(page([item('old', 1)]), enabled), isEmpty);
    final next = page([item('new', 2), item('old', 1)]);
    expect(policy.observe(next, enabled).map((i) => i.id), ['new']);
    expect(policy.observe(next, enabled), isEmpty);
    expect(policy.observe(page([item('uncovered-old', 0)]), enabled), isEmpty);
  });
  test('category preference and master switch suppress alerts without replay', () {
    final policy = NotificationPopupPolicy();
    policy.observe(page([]), enabled);
    final chat = page([item('chat', 2)]);
    expect(policy.observe(chat, enabled.copyWith(chatPush: false)), isEmpty);
    expect(policy.observe(chat, enabled), isEmpty);
    expect(policy.observe(page([item('off', 3)]), enabled.copyWith(pushEnabled: false)), isEmpty);
    expect(policy.observe(page([item('unavailable', 4)]), null), isEmpty);
  });
  test('inbox suppression, read events, cap and help priority', () {
    final policy = NotificationPopupPolicy();
    policy.observe(page([]), enabled);
    expect(policy.observe(page([item('inbox', 1)]), enabled, suppress: true), isEmpty);
    expect(policy.observe(page([item('read', 2, read: true)]), enabled), isEmpty);
    final next = policy.observe(page([item('a', 3), item('b', 4), item('c', 5), item('h', 3, category: 'help_me')]), enabled);
    expect(next.length, 3);
    expect(next.first.id, 'h');
  });
  test('server conversation target routes to messages; translations are present', () {
    expect(NotificationPopupPolicy.isConversation('Conversation'), isTrue);
    expect(NotificationPopupPolicy.isConversation('HelpRequest'), isFalse);
    const summary = 'You have a new message.';
    expect(appTextFor('en', summary), summary);
    expect(appTextFor('ta', summary), isNot(summary));
    expect(appTextFor('si', summary), isNot(summary));
  });
}
