import '../../../../core/errors/api_failure.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_transport.dart';
import '../../../trip_planning/infrastructure/trip_planning_api_repository.dart';
import '../../application/home_trip_sections.dart';
import '../../domain/entities/home_dashboard.dart';
import '../../domain/repositories/home_dashboard_repository.dart';
import '../dtos/home_dashboard_dto.dart';

/// Inject SoloServicesScope.of(context).services.protectedApi here.
/// Never create a second HTTP client or attach Bearer tokens in feature code.
final class HomeDashboardApiRepository implements HomeDashboardRepository, HomeTripCoverSource {
  const HomeDashboardApiRepository(this._protectedApi);

  final ApiClient _protectedApi;

  @override
  Future<HomeTripCover?> loadTripCover(String tripId) async {
    final repository = TripPlanningApiRepository(_protectedApi);
    final details = await repository.trip(tripId);
    final stop = firstTripStop(details.days);
    if (stop == null) return null;
    final place = stop.attraction;
    String? photo;
    final credits = <Map<String, Object?>>[];
    if (place != null && (place.googlePlaceId != null || place.photoName != null)) {
      // Provider-backed stops already have fresh details from the trip API.
      // Never look up a Google reference as if it were a local catalogue row.
      final name = place.photoName;
      if (name == null || name.isEmpty) return null;
      photo = await repository.discoverPhoto(name);
      credits.addAll(place.photoAuthors);
      credits.addAll(place.providerAttributions);
    } else {
      // Reuse the working first-page catalogue photo API and its attribution.
      final data = await repository.cataloguePhoto(stop.attractionId);
      final raw = data['photoUri'];
      photo = raw is String ? raw : null;
      for (final key in ['authors', 'attributions']) {
        final rows = data[key];
        if (rows is List) {
          credits.addAll(rows.whereType<Map>().map(
            (row) => Map<String, Object?>.from(row),
          ));
        }
      }
    }
    final uri = photo == null ? null : Uri.tryParse(photo);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return HomeTripCover(photoUri: uri.toString(),
      placeName: place?.name ?? stop.attractionName,
      credits: List.unmodifiable(credits));
  }

  @override
  Future<HomeDashboard> getDashboard() async {
    final Object? response = await _protectedApi.request(
      ApiMethod.get,
      const <String>['v1', 'me', 'home'],
    );
    final HomeDashboard dashboard;
    try {
      dashboard = HomeDashboardDto.decode(response);
    } on FormatException {
      throw const ApiFailure(ApiErrorKind.invalidResponse);
    } on TypeError {
      throw const ApiFailure(ApiErrorKind.invalidResponse);
    }

    // My Trips already reads all pages via the shared authenticated client.
    // The Home summary endpoint alone excludes ongoing/past saved records.
    try {
      final trips = await TripPlanningApiRepository(_protectedApi).trips();
      return withTripSections(dashboard.traveler, trips, now: DateTime.now());
    } on ApiFailure {
      // Keep the identity visible, but never report a failed trip request as
      // a successful empty list. The Home screen offers an explicit retry.
      return HomeDashboard(
        traveler: dashboard.traveler,
        upcomingTrips: null,
        tripListFailed: true,
      );
    } on FormatException {
      return HomeDashboard(
        traveler: dashboard.traveler,
        upcomingTrips: null,
        tripListFailed: true,
      );
    }
  }
}
