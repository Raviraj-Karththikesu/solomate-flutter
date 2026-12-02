import 'package:flutter/foundation.dart';

import '../../application/use_cases/discover_travelers.dart';
import '../../domain/entities/traveler.dart';
import '../../domain/value_objects/discovery_filters.dart';

class ExploreTravelersViewModel extends ChangeNotifier {
  ExploreTravelersViewModel(this._discoverTravelers);

  final DiscoverTravelers _discoverTravelers;

  DiscoveryFilters _filters = DiscoveryFilters();

  List<Traveler> _travelers = const [];

  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _disposed = false;

  Object? _error;

  int _requestVersion = 0;

  DiscoveryFilters get filters => _filters;

  List<Traveler> get travelers => _travelers;

  bool get isLoading => _isLoading;

  bool get hasLoaded => _hasLoaded;

  Object? get error => _error;

  bool get hasError => _error != null;

  bool get isEmpty =>
      _hasLoaded && !_isLoading && !hasError && _travelers.isEmpty;

  bool _isCurrent(int version) => !_disposed && version == _requestVersion;

  Future<void> load() async {
    if (_disposed) {
      return;
    }

    final version = ++_requestVersion;
    final requestedFilters = _filters;

    _isLoading = true;
    _error = null;

    notifyListeners();

    try {
      final result = await _discoverTravelers(requestedFilters);

      if (!_isCurrent(version)) {
        return;
      }

      _travelers = List<Traveler>.unmodifiable(result);
      _hasLoaded = true;
    } catch (error) {
      if (!_isCurrent(version)) {
        return;
      }

      _error = error;
    } finally {
      if (_isCurrent(version)) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refresh() => load();

  Future<void> applyFilters(DiscoveryFilters filters) async {
    if (_disposed) {
      return;
    }

    _filters = filters;
    _travelers = const [];
    _hasLoaded = false;

    await load();
  }

  Future<void> setSearch(String search) {
    return applyFilters(_filters.copyWith(search: search));
  }

  Future<void> setInterests(Iterable<String> interests) {
    return applyFilters(_filters.copyWith(selectedInterests: interests));
  }

  Future<void> setTripMatch(bool enabled) {
    return applyFilters(_filters.copyWith(tripMatch: enabled));
  }

  Future<void> setNearMe(bool enabled) {
    return applyFilters(_filters.copyWith(nearMe: enabled));
  }

  Future<void> clearFilters() {
    return applyFilters(DiscoveryFilters());
  }

  @override
  void dispose() {
    _disposed = true;
    _requestVersion++;
    super.dispose();
  }
}
