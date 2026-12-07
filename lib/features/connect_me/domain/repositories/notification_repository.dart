import '../entities/connect_me_notification.dart';

abstract interface class NotificationRepository {
  Future<List<ConnectMeNotification>> getNotifications();

  Future<void> markAsRead(String notificationId);
}
