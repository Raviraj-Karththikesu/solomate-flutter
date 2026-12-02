class Traveler {
  Traveler({
    required this.id,
    required this.displayName,
    this.subtitle,
    this.photoReference,
    List<String> interests = const [],
    this.biography,
    this.rating,
    this.reviewCount,
    this.tripLabel,
    this.tripMatchPercentage,
    this.isVerified,
    this.isOnline,
  }) : interests = List<String>.unmodifiable(interests);

  final String id;
  final String displayName;

  final String? subtitle;
  final String? photoReference;
  final List<String> interests;
  final String? biography;

  final double? rating;
  final int? reviewCount;

  final String? tripLabel;
  final int? tripMatchPercentage;

  final bool? isVerified;
  final bool? isOnline;
}
