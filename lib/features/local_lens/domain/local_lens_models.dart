/// A kind of local experience (food, guide, new places, festivals...), set by
/// administrators and returned by the server. Never hard-coded in the app.
final class LocalLensCategory {
  const LocalLensCategory({required this.slug, required this.name});

  final String slug;
  final String name;
}

/// A published experience offered by an approved local business.
final class LocalLensListing {
  const LocalLensListing({
    required this.id,
    required this.title,
    required this.description,
    required this.listingType,
    required this.categoryName,
    required this.categorySlug,
    required this.businessName,
    required this.locationLabel,
    required this.priceMin,
    required this.priceMax,
    required this.currencyCode,
    this.attractionId,
    this.imageMediaId,
    this.latitude,
    this.longitude,
    this.mediaIds = const [],
    this.distanceKm,
  });

  final String id;
  final String title;
  final String? description;
  final String listingType;
  final String categoryName;
  final String categorySlug;
  final String businessName;
  final String? locationLabel;
  final double? priceMin;
  final double? priceMax;
  final String? currencyCode;

  /// The catalogue place (Trip Planning attraction) this content belongs to.
  final String? attractionId;

  /// The listing's first image, when it has one.
  final String? imageMediaId;

  /// Map pin: the provider's own point, otherwise the linked place.
  final double? latitude;
  final double? longitude;

  /// Every image in display order (the first is [imageMediaId]).
  final List<String> mediaIds;

  /// Distance from the searched point, for a nearby search.
  final double? distanceKm;

  /// "350 m" or "4.7 km", or null outside a nearby search.
  String? get distanceLabel {
    final km = distanceKm;
    if (km == null) return null;
    return km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';
  }

  /// Images to show: the full list, or the single first image from an older server.
  List<String> get images =>
      mediaIds.isNotEmpty ? mediaIds : [?imageMediaId];

  /// "LKR 3,500 - 5,000", "From LKR 3,500", or null when no price was given.
  String? get priceLabel {
    final min = priceMin;
    final max = priceMax;
    if (min == null && max == null) return null;

    final currency = (currencyCode == null || currencyCode!.isEmpty)
        ? ''
        : '$currencyCode ';
    String fmt(double v) {
      final digits = v.round().toString();
      final buffer = StringBuffer();
      for (var i = 0; i < digits.length; i++) {
        if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
        buffer.write(digits[i]);
      }
      return buffer.toString();
    }

    if (min != null && max != null && min != max) {
      return '$currency${fmt(min)} - ${fmt(max)}';
    }
    if (min != null && max == null) return 'From $currency${fmt(min)}';
    return '$currency${fmt((min ?? max)!)}';
  }
}

final class LocalLensPage {
  const LocalLensPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final List<LocalLensListing> items;
  final int page;
  final int pageSize;
  final int total;

  bool get hasMore => page * pageSize < total;
}

/// The conversation a traveler opened with a Local Lens business.
final class ProviderChatStart {
  const ProviderChatStart({
    required this.connectionId,
    required this.chatUserId,
    required this.displayName,
  });

  final String connectionId;
  final String chatUserId;
  final String displayName;
}
