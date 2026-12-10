import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/permissions_notifications/application/live_alert_tracker.dart';
import 'package:solomate_flutter/features/permissions_notifications/infrastructure/notifications_api_repository.dart';

NotificationItem event(String id, String category, String summary) => NotificationItem(
  id: id, category: category, summary: summary, createdAt: DateTime.utc(2026, 12, 10),
);

void main() {
  test('pending help offer appears immediately and only once', () {
    final tracker = LiveAlertTracker();
    final offer = event('live:help_me:1', 'help_me', 'A traveler nearby needs help.');
    expect(tracker.observe('help_me', [offer], allowed: true, showInitial: true), [offer]);
    expect(tracker.observe('help_me', [offer], allowed: true, showInitial: true), isEmpty);
    tracker.observe('help_me', [], allowed: true);
    expect(tracker.observe('help_me', [offer], allowed: true), isEmpty);
  });
  test('new connection and chat events appear after their independent baseline', () {
    final tracker = LiveAlertTracker();
    final old = event('live:connect_me:old', 'connect_me', 'You have a new connection request.');
    final fresh = event('live:connect_me:new', 'connect_me', 'You have a new connection request.');
    expect(tracker.observe('connect_me', [old], allowed: true), isEmpty);
    expect(tracker.observe('connect_me', [old, fresh], allowed: true), [fresh]);
    expect(tracker.observe('chat', [], allowed: true), isEmpty);
    final chat = event('live:chat:1:2', 'chat', 'You have a new message.');
    expect(tracker.observe('chat', [chat], allowed: true), [chat]);
  });
  test('disabled preferences consume events without replay', () {
    final tracker = LiveAlertTracker();
    final offer = event('live:help_me:1', 'help_me', 'A traveler nearby needs help.');
    expect(tracker.observe('help_me', [offer], allowed: false, showInitial: true), isEmpty);
    expect(tracker.observe('help_me', [offer], allowed: true), isEmpty);
  });
  test('known live summaries are deduped; other inbox updates are kept', () {
    final offer = event('1', 'help_me', 'A traveler nearby needs help.');
    final accepted = event('2', 'help_me', 'A helper accepted your request.');
    expect(LiveAlertTracker.coveredByLiveFeed(offer, {'help_me'}), isTrue);
    expect(LiveAlertTracker.coveredByLiveFeed(offer, {}), isFalse);
    expect(LiveAlertTracker.coveredByLiveFeed(accepted, {'help_me'}), isFalse);
  });
}
