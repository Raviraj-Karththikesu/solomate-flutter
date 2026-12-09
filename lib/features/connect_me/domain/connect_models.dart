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

final class ChatFile {
  const ChatFile({required this.id, required this.name, required this.mimeType});
  final String id;
  final String name;
  final String mimeType;
}

/// A one-time location shared by a conversation participant.
final class ChatLocation {
  const ChatLocation({required this.latitude, required this.longitude, this.label});

  final double latitude;
  final double longitude;
  final String? label;

  bool get isValid => latitude.isFinite && longitude.isFinite &&
      latitude >= -90 && latitude <= 90 && longitude >= -180 && longitude <= 180;

  Uri get mapsUri => Uri.https('www.google.com', '/maps/search/', {
    'api': '1', 'query': '$latitude,$longitude',
  });
}

/// A contact explicitly shared by a conversation participant.
final class ChatContact {
  const ChatContact({required this.displayName, required this.phoneNumber});

  final String displayName;
  final String phoneNumber;

  bool get isValid => displayName.trim().isNotEmpty &&
      displayName.length <= 100 && phoneNumber.trim().isNotEmpty &&
      phoneNumber.length <= 32;
}

/// An immutable itinerary snapshot shared by an authorized chat participant.
final class SharedTripPlace {
  const SharedTripPlace({required this.attractionId, required this.name,
    required this.visitMinutes, this.plannedArrivalUtc});
  final String attractionId;
  final String name;
  final int visitMinutes;
  final DateTime? plannedArrivalUtc;
}

final class SharedTripDay {
  const SharedTripDay({required this.dayNumber, required this.date,
    required this.places});
  final int dayNumber;
  final String date;
  final List<SharedTripPlace> places;
}

final class SharedTrip {
  const SharedTrip({required this.tripId, required this.title,
    required this.districtName, required this.startDate, required this.endDate,
    required this.placeCount, required this.days});
  final String tripId;
  final String title;
  final String districtName;
  final String startDate;
  final String endDate;
  final int placeCount;
  final List<SharedTripDay> days;

  static bool canShare(String status) =>
      const {'Saved', 'InProgress', 'Active', 'Completed'}.contains(status);
}

/// Fresh provider content for display only; not part of the stored snapshot.
final class SharedTripPlaceDetails {
  const SharedTripPlaceDetails({required this.name, required this.placeId,
    required this.attributions});
  final String name;
  final String placeId;
  final List<Map<String, Object?>> attributions;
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
    this.files = const [],
    this.contact,
    this.location,
    this.sharedTrip,
  });

  final String messageId;
  final String connectionId;
  final String senderId;
  final int sequence;
  final String kind;
  final String? text;
  final String? replyToMessageId;
  final DateTime sentAt;
  final DateTime? deliveredAt;
  final DateTime? readAt;
  final DateTime? editedAt;
  final List<ChatFile> files;
  final ChatContact? contact;
  final ChatLocation? location;
  final SharedTrip? sharedTrip;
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
