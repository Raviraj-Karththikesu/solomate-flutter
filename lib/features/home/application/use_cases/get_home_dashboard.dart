import '../../domain/entities/home_dashboard.dart';
import '../../domain/repositories/home_dashboard_repository.dart';

final class GetHomeDashboard {
  const GetHomeDashboard(this._repository);

  final HomeDashboardRepository _repository;

  Future<HomeDashboard> call() => _repository.getDashboard();

  Future<HomeTripCover?> loadTripCover(String tripId) async {
    final repository = _repository;
    if (repository is HomeTripCoverSource) {
      return (repository as HomeTripCoverSource).loadTripCover(tripId);
    }
    return null;
  }
}
