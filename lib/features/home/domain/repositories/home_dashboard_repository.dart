import '../entities/home_dashboard.dart';

abstract interface class HomeDashboardRepository {
  Future<HomeDashboard> getDashboard();
}

/// Optional capability, so feature previews and existing mocks remain valid.
abstract interface class HomeTripCoverSource {
  Future<HomeTripCover?> loadTripCover(String tripId);
}
