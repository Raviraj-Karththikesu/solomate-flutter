import '../../domain/entities/traveler.dart';
import '../../domain/repositories/traveler_repository.dart';
import '../../domain/value_objects/discovery_filters.dart';

class DiscoverTravelers {
  const DiscoverTravelers(this._repository);

  final TravelerRepository _repository;

  Future<List<Traveler>> call(DiscoveryFilters filters) async {
    final travelers = await _repository.discoverTravelers(filters);

    return List<Traveler>.unmodifiable(travelers);
  }
}
