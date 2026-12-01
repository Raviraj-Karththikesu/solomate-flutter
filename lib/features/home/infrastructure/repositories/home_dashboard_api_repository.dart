import '../../../../core/errors/api_failure.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_transport.dart';
import '../../domain/entities/home_dashboard.dart';
import '../../domain/repositories/home_dashboard_repository.dart';
import '../dtos/home_dashboard_dto.dart';

/// Inject SoloServicesScope.of(context).services.protectedApi here.
/// Never create a second HTTP client or attach Bearer tokens in feature code.
final class HomeDashboardApiRepository implements HomeDashboardRepository {
  const HomeDashboardApiRepository(this._protectedApi);

  final ApiClient _protectedApi;

  @override
  Future<HomeDashboard> getDashboard() async {
    final Object? response = await _protectedApi.request(
      ApiMethod.get,
      const <String>['v1', 'me', 'home'],
    );
    try {
      return HomeDashboardDto.decode(response);
    } on FormatException {
      throw const ApiFailure(ApiErrorKind.invalidResponse);
    } on TypeError {
      throw const ApiFailure(ApiErrorKind.invalidResponse);
    }
  }
}
