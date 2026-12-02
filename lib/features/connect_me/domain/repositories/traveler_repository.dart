import '../entities/traveler.dart';
import '../value_objects/discovery_filters.dart';

abstract interface class TravelerRepository {
  Future<List<Traveler>> discoverTravelers(DiscoveryFilters filters);

  Future<Traveler> getTravelerDetails(String travelerId);
}
