import '../../domain/entities/traveler.dart';
import '../../domain/repositories/traveler_repository.dart';

class GetTravelerDetails {
  const GetTravelerDetails(this._repository);

  final TravelerRepository _repository;

  Future<Traveler> call(String travelerId) async {
    if (travelerId.trim().isEmpty) {
      throw ArgumentError.value(
        travelerId,
        'travelerId',
        'Traveler ID cannot be empty.',
      );
    }

    return _repository.getTravelerDetails(travelerId);
  }
}
