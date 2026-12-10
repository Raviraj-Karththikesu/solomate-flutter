/// Domain models for HelpMe (Task 03). Plain data only.
library;

final class HelpCategories {
  const HelpCategories({required this.categories, required this.urgencies});

  final List<String> categories;
  final List<String> urgencies;
}

/// Request lifecycle, matching the server's numeric statuses.
abstract final class HelpStatus {
  static const searching = 1;
  static const waitingAcceptance = 2;
  static const accepted = 3;
  static const onTheWay = 4;
  static const arrived = 5;
  static const completed = 6;
  static const cancelled = 7;
  static const unfulfilled = 8;
  static const expired = 9;

  static bool isActive(int status) => status >= searching && status <= arrived;

  static bool isSearching(int status) =>
      status == searching || status == waitingAcceptance;

  static String label(int status) => switch (status) {
    searching => 'Looking for helpers',
    waitingAcceptance => 'Waiting for a helper to accept',
    accepted => 'Helper assigned',
    onTheWay => 'Helper is on the way',
    arrived => 'Helper has arrived',
    completed => 'Completed',
    cancelled => 'Cancelled',
    unfulfilled => 'No helper available',
    expired => 'Expired',
    _ => 'Unknown',
  };
}

/// Where the assigned helper is going (the traveler's exact point).
final class HelpDestination {
  const HelpDestination({
    required this.latitude,
    required this.longitude,
    this.label,
  });

  final double latitude;
  final double longitude;
  final String? label;
}

/// The helper's live position while on the way, as the server last reported.
final class HelpTracking {
  const HelpTracking({
    required this.active,
    required this.status,
    this.latitude,
    this.longitude,
    this.updatedAt,
    this.isStale = false,
    this.remainingMeters,
    this.remainingSeconds,
    this.estimatedArrival,
    this.routePolyline,
  });

  final bool active;
  final String status;
  final double? latitude;
  final double? longitude;
  final DateTime? updatedAt;
  final bool isStale;
  final int? remainingMeters;
  final int? remainingSeconds;
  final DateTime? estimatedArrival;
  final String? routePolyline;

  bool get hasPosition =>
      active && latitude != null && longitude != null && updatedAt != null;
}

final class HelpAssignment {
  const HelpAssignment({
    required this.assignmentId,
    required this.requestId,
    required this.helperName,
    required this.status,
    required this.version,
    this.assignedAt,
    this.helperUserId,
  });

  final String assignmentId;
  final String requestId;
  final String helperName;
  final String? helperUserId;

  /// 1 assigned, 2 on the way, 3 arrived, 4 completed, 5 cancelled.
  final int status;
  final String version;
  final DateTime? assignedAt;

  bool get canMarkOnTheWay => status == 1;
  bool get canMarkArrived => status == 2;

  String get statusLabel => switch (status) {
    1 => 'Assigned',
    2 => 'On the way',
    3 => 'Arrived',
    4 => 'Completed',
    5 => 'Cancelled',
    _ => 'Unknown',
  };
}

final class HelpRequest {
  const HelpRequest({
    required this.requestId,
    required this.categoryCode,
    required this.urgency,
    required this.details,
    required this.status,
    required this.createdAt,
    required this.version,
    this.expiresAt,
    this.locationLabel,
    this.assignment,
  });

  final String requestId;
  final String categoryCode;
  final String urgency;
  final String details;
  final int status;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final String? locationLabel;
  final HelpAssignment? assignment;
  final String version;

  bool get isActive => HelpStatus.isActive(status);
}

final class HelpOffer {
  const HelpOffer({
    required this.offerId,
    required this.requestId,
    required this.categoryCode,
    required this.urgency,
    required this.status,
    required this.sentAt,
    required this.expiresAt,
    required this.version,
    this.locationLabel,
  });

  final String offerId;
  final String requestId;
  final String categoryCode;
  final String urgency;
  final String? locationLabel;

  /// 1 pending, 2 accepted, 3 declined, 4 expired, 5 withdrawn.
  final int status;
  final DateTime sentAt;
  final DateTime expiresAt;
  final String version;

  bool get isPending => status == 1 && expiresAt.isAfter(DateTime.now());
}

final class HelpingMode {
  const HelpingMode({
    required this.enabled,
    required this.isAvailable,
    required this.hasActiveAssignment,
    required this.version,
  });

  final bool enabled;
  final bool isAvailable;
  final bool hasActiveAssignment;
  final String version;
}

final class HelperAvailability {
  const HelperAvailability({
    required this.isAvailable,
    required this.hasUsableLocation,
    required this.version,
    this.lastAvailabilityAt,
  });

  final bool isAvailable;
  final bool hasUsableLocation;
  final DateTime? lastAvailabilityAt;

  bool get isFresh => isAvailable && hasUsableLocation &&
      lastAvailabilityAt != null &&
      DateTime.now().difference(lastAvailabilityAt!) < const Duration(seconds: 90);
  final String version;
}

String categoryLabel(String code) {
  final lower = code.toLowerCase().replaceAll('_', ' ');
  return lower.isEmpty ? code : lower[0].toUpperCase() + lower.substring(1);
}

/// Average stars the people this traveler helped gave them.
final class HelperRating {
  const HelperRating({required this.averageStars, required this.ratingCount});

  /// Null until someone has rated them.
  final double? averageStars;
  final int ratingCount;

  bool get hasRating => averageStars != null && ratingCount > 0;

  /// One decimal place, for example "4.5".
  String get label => hasRating ? averageStars!.toStringAsFixed(1) : '–';
}
