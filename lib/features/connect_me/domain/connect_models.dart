/// Domain models for Connect Me (Task 02). Plain data only.
library;

final class DiscoveryPreferences {
  const DiscoveryPreferences({
    required this.discoveryEnabled,
    required this.showOnlineStatus,
    required this.nearMeEnabled,
  });

  final bool discoveryEnabled;
  final bool showOnlineStatus;
  final bool nearMeEnabled;
}

final class DiscoveredTraveler {
  const DiscoveredTraveler({
    required this.userId,
    required this.fullName,
    required this.interests,
    required this.connectionStatus,
    required this.emailVerified,
    this.country,
    this.matchPercentage,
  });

  final String userId;
  final String fullName;
  final String? country;
  final List<String> interests;
  final int? matchPercentage;
  final bool emailVerified;

  /// `None`, `Pending`, `Active` or `Disconnected`.
  final String connectionStatus;
}

final class TravelerPage {
  const TravelerPage({
    required this.travelers,
    required this.hasMore,
    this.nextCursor,
  });

  final List<DiscoveredTraveler> travelers;
  final bool hasMore;
  final String? nextCursor;
}

final class TravelerProfile {
  const TravelerProfile({
    required this.userId,
    required this.fullName,
    required this.interests,
    required this.connectionStatus,
    required this.emailVerified,
    this.country,
    this.bio,
    this.matchPercentage,
  });

  final String userId;
  final String fullName;
  final String? country;
  final String? bio;
  final List<String> interests;
  final int? matchPercentage;
  final bool emailVerified;
  final String connectionStatus;
}

final class ConnectionRequest {
  const ConnectionRequest({
    required this.requestId,
    required this.senderId,
    required this.senderName,
    required this.recipientId,
    required this.recipientName,
    required this.status,
    required this.createdAt,
    required this.version,
  });

  final String requestId;
  final String senderId;
  final String senderName;
  final String recipientId;
  final String recipientName;

  /// `Pending`, `Accepted`, `Declined` or `Cancelled`.
  final String status;
  final DateTime createdAt;
  final String version;

  bool get isPending => status == 'Pending';
}

final class Connection {
  const Connection({
    required this.connectionId,
    required this.travelerId,
    required this.fullName,
    required this.connectedAt,
  });

  final String connectionId;
  final String travelerId;
  final String fullName;
  final DateTime connectedAt;
}

final class BlockedTraveler {
  const BlockedTraveler({required this.travelerId, required this.fullName});

  final String travelerId;
  final String fullName;
}

final class ChatConversation {
  const ChatConversation({
    required this.connectionId,
    required this.travelerId,
    required this.fullName,
    required this.unreadCount,
    required this.isPinned,
    required this.isMuted,
    required this.isArchived,
    required this.markedUnread,
    required this.isBlocked,
    required this.version,
    this.lastMessage,
    this.lastMessageAt,
  });

  final String connectionId;
  final String travelerId;
  final String fullName;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool isPinned;
  final bool isMuted;
  final bool isArchived;
  final bool markedUnread;
  final bool isBlocked;
  final String version;
}

/// A read-only snapshot of a trip shared in a chat. It carries no notes.
final class SharedTrip {
  const SharedTrip({
    required this.tripId,
    required this.title,
    required this.startDate,
    required this.endDate,
    required this.placeCount,
    required this.days,
    this.districtName,
  });

  final String tripId;
  final String title;
  final String? districtName;
  final String startDate;
  final String endDate;
  final int placeCount;
  final List<SharedTripDay> days;

  static bool canShare(String status) =>
      const ['Saved', 'Active', 'InProgress', 'Completed'].contains(status);

  String get dates =>
      startDate == endDate ? startDate : '$startDate to $endDate';
}

final class SharedTripPlaceDetail {
  const SharedTripPlaceDetail({required this.name, required this.attributions});
  final String name;
  final List<Map<String, Object?>> attributions;
}

final class SharedTripDay {
  const SharedTripDay({
    required this.dayNumber,
    required this.date,
    required this.places,
  });

  final int dayNumber;
  final String date;
  final List<SharedTripPlace> places;
}

final class SharedTripPlace {
  const SharedTripPlace({
    required this.name,
    required this.visitMinutes,
    this.attractionId,
    this.arrival,
  });

  final String name;
  final String? attractionId;
  final int visitMinutes;
  final DateTime? arrival;
}

/// A photo or PDF attached to a chat message.
final class ChatAttachment {
  const ChatAttachment({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
  });

  final String id;
  final String name;
  final String mimeType;
  final int sizeBytes;

  bool get isImage => mimeType.startsWith('image/');

  @override
  bool operator ==(Object other) => other is ChatAttachment && other.id == id;

  @override
  int get hashCode => id.hashCode;

  String get sizeLabel => sizeBytes >= 1024 * 1024
      ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(sizeBytes / 1024).ceil()} KB';
}

final class ChatMessage {
  const ChatMessage({
    required this.messageId,
    required this.connectionId,
    required this.senderId,
    required this.sequence,
    required this.kind,
    required this.sentAt,
    required this.isDeleted,
    required this.isForwarded,
    required this.version,
    this.text,
    this.replyToMessageId,
    this.deliveredAt,
    this.readAt,
    this.editedAt,
    this.latitude,
    this.longitude,
    this.locationLabel,
    this.contactName,
    this.contactPhone,
    this.tripShare,
    this.attachments = const [],
  });

  final String messageId;
  final String connectionId;
  final String senderId;
  final int sequence;
  final String kind;

  /// A shared location pin (kind `Location`); fixed once sent.
  final double? latitude;
  final double? longitude;
  final String? locationLabel;

  /// A shared contact (kind `Contact`).
  final String? contactName;
  final String? contactPhone;

  bool get hasLocation => latitude != null && longitude != null;

  /// A shared trip plan (kind `TripShare`): a read-only snapshot.
  final SharedTrip? tripShare;

  /// Photos or a PDF (kinds `Image` and `Pdf`).
  final List<ChatAttachment> attachments;
  final String? text;
  final String? replyToMessageId;
  final DateTime sentAt;
  final DateTime? deliveredAt;
  final DateTime? readAt;
  final DateTime? editedAt;
  final bool isDeleted;
  final bool isForwarded;
  final String version;

  /// What a conversation shows for this message.
  String get preview {
    if (isDeleted) return 'This message was deleted';

    return switch (kind) {
      'Text' => text ?? '',
      'Image' => 'Photo',
      'Pdf' => 'Document',
      'Location' => 'Shared a location',
      'Contact' => 'Shared a contact',
      'TripShare' => 'Shared a trip plan',
      _ => text ?? '',
    };
  }
}

/// Report reasons offered by the app (free text on the wire, 80 characters max).
const reportCategories = <String>[
  'Harassment',
  'Spam',
  'Inappropriate content',
  'Fake profile',
  'Safety concern',
  'Other',
];
