import '../../trip_planning/domain/trip_models.dart';
import 'popular_destination.dart';
import '../../trip_planning/infrastructure/trip_planning_api_repository.dart';

/// A destination as Home shows it: an attraction plus the district it is in.
final class Destination {
  const Destination({required this.attraction, required this.districtName});

  final Attraction attraction;
  final String districtName;

  String get id => attraction.attractionId;
  String get name => attraction.name;
  String? get imageUrl => attraction.imageUrl;
}

/// Reads the server's destination catalogue once and caches it for Home,
/// Explore and search. Only catalogue data is used; ratings are never invented.
final class DestinationCatalog {
  DestinationCatalog(this._trips);

  final TripPlanningApiRepository _trips;

  /// For live Google places where the catalogue has none.
  TripPlanningApiRepository get trips => _trips;

  List<CatalogueItem>? _districts;
  final Map<String, List<Destination>> _byDistrict = {};

  Future<List<CatalogueItem>> districts() async =>
      _districts ??= await _trips.districts();

  Future<List<Destination>> inDistrict(CatalogueItem district) async {
    final cached = _byDistrict[district.id];
    if (cached != null) return cached;

    final attractions = await _trips.searchAttractions(
      districtId: district.id,
      origin: TripAnchor.all.first,
      radiusKm: 500,
    );
    final list = [
      for (final item in attractions)
        Destination(attraction: item, districtName: district.name),
    ];

    return _byDistrict[district.id] = list;
  }

  /// Every destination in every district (cached after the first call).
  Future<List<Destination>> all() async {
    final districts = await this.districts();
    final lists = await Future.wait(districts.map(inDistrict));

    return [for (final list in lists) ...list];
  }

  /// Live Google recommendations, not persisted or polled with trip updates.
  Future<List<PopularDestination>> livePopular() async {
    final data = await _trips.popularDestinations();
    final raw = data['places'];
    if (raw is! List) throw const FormatException('Invalid popular destination response.');
    // Existing catalogue IDs enable the shared favourites store where possible.
    List<Destination> catalogue = const [];
    try { catalogue = await all(); } on Object { /* Live recommendations still work. */ }
    final places = <PopularDestination>[];
    final seen = <String>{};
    for (final row in raw.whereType<Map>()) {
      final place = PopularDestination.decode(Map<String, Object?>.from(row), catalogue);
      if (place != null && seen.add(place.id)) places.add(place);
    }
    places.sort((a,b) {
      final count = b.reviewCount.compareTo(a.reviewCount);
      if (count != 0) return count;
      final rating = b.rating.compareTo(a.rating);
      return rating != 0 ? rating : a.id.compareTo(b.id);
    });
    return places.take(8).toList(growable: false);
  }

  Future<String?> popularPhoto(String name) => _trips.discoverPhoto(name);

  /// A short, varied selection for Home: one headline place from a few
  /// districts, preferring the well-known sights.
  Future<List<Destination>> popular({int count = 3}) async {
    const preferred = [
      'Nine Arch Bridge',
      'Temple of the Sacred Tooth Relic',
      'Galle Fort',
      'Sigiriya Rock Fortress',
      'Mirissa Beach',
    ];
    final everything = await all();
    final picked = <Destination>[];

    for (final name in preferred) {
      final match = everything.where((d) => d.name == name).firstOrNull;
      if (match != null && picked.length < count) picked.add(match);
    }

    for (final item in everything) {
      if (picked.length >= count) break;
      if (!picked.any((p) => p.id == item.id)) picked.add(item);
    }

    return picked;
  }

  /// Case-insensitive match on name, description and district.
  Future<List<Destination>> search(String query) async {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];

    return (await all())
        .where(
          (d) =>
              d.name.toLowerCase().contains(needle) ||
              d.districtName.toLowerCase().contains(needle) ||
              (d.attraction.description ?? '').toLowerCase().contains(needle),
        )
        .toList(growable: false);
  }
}
