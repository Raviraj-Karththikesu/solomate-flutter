import 'package:flutter/foundation.dart';

import '../../../../core/errors/api_failure.dart';
import '../../application/use_cases/get_home_dashboard.dart';
import '../../domain/entities/home_dashboard.dart';

enum HomeLoadStatus { idle, loading, ready, failed }

/// Owns UI state only. Authentication, HTTP, and session state stay centralized.
final class HomeDashboardViewModel extends ChangeNotifier {
  HomeDashboardViewModel(this._loadDashboard);

  final GetHomeDashboard _loadDashboard;

  HomeLoadStatus _status = HomeLoadStatus.idle;
  HomeDashboard? _dashboard;
  ApiFailure? _failure;
  int _generation = 0;
  bool _disposed = false;

  HomeLoadStatus get status => _status;
  HomeDashboard? get dashboard => _dashboard;
  ApiFailure? get failure => _failure;

  Future<HomeTripCover?> loadTripCover(String tripId) =>
      _loadDashboard.loadTripCover(tripId);

  Future<void> load() async {
    if (_disposed) return;
    final generation = ++_generation;
    _status = HomeLoadStatus.loading;
    _failure = null;
    notifyListeners();

    try {
      final result = await _loadDashboard();
      if (_disposed || generation != _generation) return;
      _dashboard = result;
      _status = HomeLoadStatus.ready;
      notifyListeners();
    } on ApiFailure catch (failure) {
      if (_disposed || generation != _generation) return;
      _dashboard = null;
      _failure = failure;
      _status = HomeLoadStatus.failed;
      notifyListeners();
    } on Object {
      if (_disposed || generation != _generation) return;
      _dashboard = null;
      _failure = const ApiFailure(ApiErrorKind.transport);
      _status = HomeLoadStatus.failed;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _generation++;
    _disposed = true;
    super.dispose();
  }
}
