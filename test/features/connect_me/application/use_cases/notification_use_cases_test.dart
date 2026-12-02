import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/connect_me_notification.dart';
import 'package:solomate_flutter/features/connect_me/domain/repositories/notification_repository.dart';
import 'package:solomate_flutter/features/connect_me/application/use_cases/notification_use_cases.dart';

class FakeNotificationRepository implements NotificationRepository {
  List<ConnectMeNotification> notifications = [];

  int getCalls = 0;
  int readCalls = 0;

  String? lastNotificationId;

  Object? failure;

  void checkFailure() {
    final error = failure;

    if (error != null) {
      throw error;
    }
  }

  @override
  Future<List<ConnectMeNotification>> getNotifications() async {
    getCalls++;
    checkFailure();

    return notifications;
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    readCalls++;
    checkFailure();

    lastNotificationId = notificationId;
  }
}

void main() {
  late FakeNotificationRepository repository;

  const unread = ConnectMeNotification(
    id: 'notification-1',
    type: ConnectMeNotificationType.connectionRequest,
    relatedRequestId: 'request-test-id',
  );

  final read = ConnectMeNotification(
    id: 'notification-2',
    type: ConnectMeNotificationType.newMessage,
    readAt: DateTime.utc(2026, 12, 1),
  );

  setUp(() {
    repository = FakeNotificationRepository();
  });

  group('GetConnectMeNotifications', () {
    test('retrieves existing notifications', () async {
      repository.notifications = [unread, read];

      final result = await GetConnectMeNotifications(repository)();

      expect(repository.getCalls, 1);
      expect(result, [unread, read]);
    });

    test('preserves empty notification collections', () async {
      final result = await GetConnectMeNotifications(repository)();

      expect(result, isEmpty);
    });

    test('returned notifications remain immutable', () async {
      repository.notifications = [unread];

      final result = await GetConnectMeNotifications(repository)();

      expect(() => result.clear(), throwsUnsupportedError);

      repository.notifications.clear();

      expect(result.single, same(unread));
    });

    test('propagates retrieval errors', () async {
      final error = StateError('Notifications unavailable');

      repository.failure = error;

      await expectLater(
        GetConnectMeNotifications(repository)(),
        throwsA(same(error)),
      );
    });
  });

  group('GetUnreadNotificationCount', () {
    const useCase = GetUnreadNotificationCount();

    test('counts only unread notifications', () {
      expect(useCase([unread, read]), 1);
    });

    test('empty collections return zero', () {
      expect(useCase([]), 0);
    });

    test('read notifications return zero', () {
      expect(useCase([read]), 0);
    });

    test('preserves actual unread counts above 99', () {
      final notifications = List<ConnectMeNotification>.generate(
        120,
        (index) => ConnectMeNotification(
          id: 'notification-$index',
          type: ConnectMeNotificationType.newMessage,
        ),
      );

      expect(useCase(notifications), 120);
    });
  });

  group('MarkConnectMeNotificationAsRead', () {
    test('forwards the unique notification ID', () async {
      await MarkConnectMeNotificationAsRead(repository)(unread.id);

      expect(repository.readCalls, 1);

      expect(repository.lastNotificationId, unread.id);
    });

    test('rejects missing notification IDs', () async {
      for (final id in ['', '   ', '\n\t']) {
        await expectLater(
          MarkConnectMeNotificationAsRead(repository)(id),
          throwsArgumentError,
        );
      }

      expect(repository.readCalls, 0);
    });

    test('propagates read operation failures', () async {
      final error = StateError('Mark as read unavailable');

      repository.failure = error;

      await expectLater(
        MarkConnectMeNotificationAsRead(repository)(unread.id),
        throwsA(same(error)),
      );

      expect(repository.lastNotificationId, isNull);
    });
  });
}
