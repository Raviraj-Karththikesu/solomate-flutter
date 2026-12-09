import 'package:flutter/foundation.dart';

import '../../../../core/errors/api_failure.dart';
import '../../application/use_cases/profile_collections_use_cases.dart';
import '../../domain/entities/profile_collections.dart';
import '../../infrastructure/dtos/profile_collections_dto.dart';

enum CollectionStatus { idle, loading, ready, failed }

/// Keeps reads separate and never retries non-idempotent mutations automatically.
final class ProfileCollectionsViewModel extends ChangeNotifier {
  ProfileCollectionsViewModel(this._actions);

  final ProfileCollectionsUseCases _actions;
  CollectionStatus _contactsStatus = CollectionStatus.idle;
  CollectionStatus _interestsStatus = CollectionStatus.idle;
  CollectionStatus _placesStatus = CollectionStatus.idle;
  List<EmergencyContact> _contacts = const [];
  List<TravelInterest> _interests = const [];
  List<SavedPlace> _places = const [];
  ApiFailure? _contactsError;
  ApiFailure? _interestsError;
  ApiFailure? _placesError;
  ApiFailure? _mutationError;
  bool _busy = false;
  bool _disposed = false;

  CollectionStatus get contactsStatus => _contactsStatus;
  CollectionStatus get interestsStatus => _interestsStatus;
  CollectionStatus get placesStatus => _placesStatus;
  List<EmergencyContact> get contacts => _contacts;
  List<TravelInterest> get interests => _interests;
  List<SavedPlace> get savedPlaces => _places;
  ApiFailure? get contactsError => _contactsError;
  ApiFailure? get interestsError => _interestsError;
  ApiFailure? get placesError => _placesError;
  ApiFailure? get mutationError => _mutationError;
  bool get busy => _busy;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  ApiFailure _toFailure(Object error) => error is ApiFailure
      ? error
      : const ApiFailure(ApiErrorKind.invalidResponse);

  Future<void> loadContacts() async {
    if (_disposed || _contactsStatus == CollectionStatus.loading) return;
    _contactsStatus = CollectionStatus.loading;
    _contactsError = null;
    _notify();
    try {
      final result = await _actions.getContacts();
      if (_disposed) return;
      _contacts = result;
      _contactsStatus = CollectionStatus.ready;
    } on Object catch (error) {
      if (_disposed) return;
      _contactsError = _toFailure(error);
      _contactsStatus = CollectionStatus.failed;
    }
    _notify();
  }

  Future<void> loadInterests() async {
    if (_disposed || _interestsStatus == CollectionStatus.loading) return;
    _interestsStatus = CollectionStatus.loading;
    _interestsError = null;
    _notify();
    try {
      final result = await _actions.getInterests();
      if (_disposed) return;
      _interests = result;
      _interestsStatus = CollectionStatus.ready;
    } on Object catch (error) {
      if (_disposed) return;
      _interestsError = _toFailure(error);
      _interestsStatus = CollectionStatus.failed;
    }
    _notify();
  }

  Future<void> loadSavedPlaces() async {
    if (_disposed || _placesStatus == CollectionStatus.loading) return;
    _placesStatus = CollectionStatus.loading;
    _placesError = null;
    _notify();
    try {
      final result = await _actions.getSavedPlaces();
      if (_disposed) return;
      _places = result;
      _placesStatus = CollectionStatus.ready;
    } on Object catch (error) {
      if (_disposed) return;
      _placesError = _toFailure(error);
      _placesStatus = CollectionStatus.failed;
    }
    _notify();
  }

  Future<bool> createContact(ContactDraft draft) async => _mutate(() async {
    final created = await _actions.createContact(draft);
    if (_disposed) return;
    _contacts = List.unmodifiable(
      [..._contacts, created]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
    );
    _notify();
  });

  Future<bool> updateContact(String id, ContactDraft draft) async => _mutate(
    () async {
      final updated = await _actions.updateContact(id, draft);
      if (_disposed) return;
      _contacts = List.unmodifiable(
        _contacts.map((contact) => contact.contactId == id ? updated : contact),
      );
      _notify();
    },
  );

  Future<bool> deleteContact(String id) async => _mutate(() async {
    await _actions.deleteContact(id);
    if (_disposed) return;
    _contacts = List.unmodifiable(
      _contacts.where((contact) => contact.contactId != id),
    );
    _notify();
  });

  Future<bool> removeSavedPlace(String id) async => _mutate(() async {
    await _actions.removeSavedPlace(id);
    if (_disposed) return;
    _places = List.unmodifiable(
      _places.where((place) => place.attractionId != id),
    );
    _notify();
  });

  Future<bool> replaceInterests(
    List<String> ids, {
    Iterable<String>? catalogueIds,
  }) async {
    return _mutate(() async {
      if (catalogueIds != null && _interestsStatus != CollectionStatus.ready) {
        throw const ApiFailure(ApiErrorKind.invalidRequest);
      }
      ProfileCollectionsDto.validateInterestIds(ids);
      // The catalogue picker may add active server catalogue entries.
      // Other callers without a catalogue can only retain/remove saved IDs.
      final allowedIds = (catalogueIds ??
              _interests.map((interest) => interest.interestId))
          .map((id) => id.toLowerCase())
          .toSet();
      if (ids.any((id) => !allowedIds.contains(id.toLowerCase()))) {
        throw const FormatException('Unknown interest identifier.');
      }
      final selected = await _actions.replaceInterests(ids);
      if (_disposed) return;
      _interests = selected;
      _notify();
    });
  }

  Future<bool> _mutate(Future<void> Function() operation) async {
    if (_disposed || _busy) return false;
    _busy = true;
    _mutationError = null;
    _notify();
    try {
      await operation();
      return !_disposed;
    } on FormatException {
      if (!_disposed) {
        _mutationError = const ApiFailure(ApiErrorKind.invalidRequest);
      }
      return false;
    } on Object catch (error) {
      if (!_disposed) _mutationError = _toFailure(error);
      return false;
    } finally {
      if (!_disposed) {
        _busy = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
