final class NearMeLiveTraveler {
  const NearMeLiveTraveler({
    required this.userId,
    required this.fullName,
    required this.country,
    required this.emailVerified,
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.distanceKm,
    required this.expiresAtUtc,
  });

  final String userId;
  final String fullName;
  final String? country;
  final bool emailVerified;
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final double distanceKm;
  final DateTime expiresAtUtc;

  factory NearMeLiveTraveler.fromJson(Map<String, Object?> json) =>
      NearMeLiveTraveler(
        userId: json['userId'] as String,
        fullName: json['fullName'] as String,
        country: json['country'] as String?,
        emailVerified: json['emailVerified'] as bool,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        accuracyMeters: (json['accuracyMeters'] as num).toDouble(),
        distanceKm: (json['distanceKm'] as num).toDouble(),
        expiresAtUtc: DateTime.parse(json['expiresAtUtc'] as String),
      );

  bool get isFresh => expiresAtUtc.isAfter(DateTime.now().toUtc());
}
