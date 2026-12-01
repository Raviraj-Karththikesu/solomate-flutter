import 'package:flutter/foundation.dart';

import '../../../core/errors/api_failure.dart';
import '../../../shared/state/loadable.dart';
import '../../profile_settings/domain/repositories/profile_collections_repository.dart';

/// The single source of truth for saved destinations. Home hearts, Explore, the
/// destination page and the Profile "Saved Places" count all read this store
/// (BR-HOME-07), so they can never disagree.
///
/// A heart changes immediately, and is rolled back with an error if the server
/// does not confirm (success is never shown for an unconfirmed save).
final class SavedPlacesStore extends ChangeNotifier {
  SavedPlacesStore(this._repository);

  final ProfileCollectionsRepository _repository;

  final Set<String> _ids = {};
  final Set<String> _pending = {};
  bool _loaded = false;
  bool _disposed = false;

  bool get isLoaded => _loaded;
  int get count => _ids.length;

  bool isSaved(String attractionId) => _ids.contains(attractionId);
  bool isPending(String attractionId) => _pending.contains(attractionId);

  Future<void> load() async {
    try {
      final places = await _repository.getSavedPlaces();
      _ids
        ..clear()
        ..addAll(places.map((place) => place.attractionId));
      _loaded = true;
      _notify();
    } on Object {
      // Hearts start empty; saving still works and the next load corrects them.
    }
  }

  /// Toggles a save. Returns null on success, or a message to show the user.
  Future<String?> toggle(String attractionId) async {
    if (_pending.contains(attractionId)) return null;
    final wasSaved = _ids.contains(attractionId);

    _pending.add(attractionId);
    wasSaved ? _ids.remove(attractionId) : _ids.add(attractionId);
    _notify();

    String? problem;

    try {
      if (wasSaved) {
        await _repository.removeSavedPlace(attractionId);
      } else {
        await _repository.savePlace(attractionId);
      }
    } on Object catch (error) {
      wasSaved ? _ids.add(attractionId) : _ids.remove(attractionId);
      problem = failureOf(error).kind == ApiErrorKind.conflict
          ? 'This place cannot be saved right now.'
          : 'Could not update your saved places. Try again.';
    }

    _pending.remove(attractionId);
    _notify();
    return problem;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
