import '../../domain/entities/connect_me_notification.dart';
import '../../domain/repositories/notification_repository.dart';

class GetConnectMeNotifications {
  const GetConnectMeNotifications(this._repository);

  final NotificationRepository _repository;

  Future<List<ConnectMeNotification>> call() async {
    final notifications = await _repository.getNotifications();

    return List<ConnectMeNotification>.unmodifiable(notifications);
  }
}

class GetUnreadNotificationCount {
  const GetUnreadNotificationCount();

  int call(Iterable<ConnectMeNotification> notifications) {
    return notifications.where((item) => item.isUnread).length;
  }
}

class MarkConnectMeNotificationAsRead {
  const MarkConnectMeNotificationAsRead(this._repository);

  final NotificationRepository _repository;

  Future<void> call(String notificationId) async {
    if (notificationId.trim().isEmpty) {
      throw ArgumentError.value(
        notificationId,
        'notificationId',
        'Notification ID cannot be empty.',
      );
    }

    await _repository.markAsRead(notificationId);
  }
}
