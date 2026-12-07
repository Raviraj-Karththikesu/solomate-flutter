enum ChatMessageType { text, image, document, location, contact, unknown }

enum ChatMessageDeliveryStatus {
  pending,
  sent,
  delivered,
  read,
  failed,
  unknown,
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.type,
    this.text,
    this.createdAt,
    this.deliveryStatus = ChatMessageDeliveryStatus.unknown,
  });

  final String id;
  final String conversationId;
  final String senderId;

  final ChatMessageType type;
  final String? text;
  final DateTime? createdAt;

  final ChatMessageDeliveryStatus deliveryStatus;

  bool isOutgoingFor(String currentTravelerId) => senderId == currentTravelerId;

  bool get isRead => deliveryStatus == ChatMessageDeliveryStatus.read;

  bool get isDelivered =>
      deliveryStatus == ChatMessageDeliveryStatus.delivered ||
      deliveryStatus == ChatMessageDeliveryStatus.read;
}
