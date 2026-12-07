enum ConnectMeNotificationType {
  connectionRequest,
  connectionAccepted,
  newMessage,
  unknown,
}

class ConnectMeNotification {
  const ConnectMeNotification({
    required this.id,
    required this.type,
    this.title,
    this.body,
    this.createdAt,
    this.readAt,
    this.relatedTravelerId,
    this.relatedRequestId,
    this.relatedConversationId,
  });

  final String id;
  final ConnectMeNotificationType type;

  final String? title;
  final String? body;

  final DateTime? createdAt;
  final DateTime? readAt;

  final String? relatedTravelerId;
  final String? relatedRequestId;
  final String? relatedConversationId;

  bool get isRead => readAt != null;

  bool get isUnread => !isRead;
}
