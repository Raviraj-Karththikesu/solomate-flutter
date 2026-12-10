import 'package:flutter/foundation.dart';

import '../../../../core/errors/api_failure.dart';
import '../../application/use_cases/profile_settings_use_cases.dart';
import '../../domain/entities/profile_details.dart';
import '../../domain/entities/traveler_preferences.dart';

enum ProfileScreenStatus { idle, loading, ready, missing, failed }

/// A picture chosen in the profile editor, uploaded after the profile is saved.
final class ProfilePhotoUpload {
  const ProfilePhotoUpload({
    required this.bytes,
    required this.fileName,
    required this.contentType,
  });

  final Uint8List bytes;
  final String fileName;
  final String contentType;
}

/// Feature-only state owner. Session, transport and route activation remain central.
final class ProfileSettingsViewModel extends ChangeNotifier {
  ProfileSettingsViewModel(this._actions);
  final ProfileSettingsUseCases _actions;
  ProfileScreenStatus _status = ProfileScreenStatus.idle;
  ProfileDetails? _profile;
  TravelerPreferences? _preferences;
  ApiFailure? _failure;
  bool _saving = false;
  bool _disposed = false;
  int _generation = 0;

  ProfileScreenStatus get status => _status;
  ProfileDetails? get profile => _profile;
  TravelerPreferences? get preferences => _preferences;
  ApiFailure? get failure => _failure;
  bool get saving => _saving;

  Future<void> load() async {
    if (_disposed || _saving) return;
    final current = ++_generation;
    _status = ProfileScreenStatus.loading;
    _failure = null;
    notifyListeners();
    try {
      final value = await _actions.getProfile();
      if (_disposed || current != _generation) return;
      _profile = value;
      _status = ProfileScreenStatus.ready;
      notifyListeners();
    } on ApiFailure catch (failure) {
      if (_disposed || current != _generation) return;
      _profile = null;
      // A missing profile is a state, not an error to show in the editor.
      _failure = failure.statusCode == 404 ? null : failure;
      _status = failure.statusCode == 404
          ? ProfileScreenStatus.missing
          : ProfileScreenStatus.failed;
      notifyListeners();
    } on Object {
      if (_disposed || current != _generation) return;
      _profile = null;
      _failure = const ApiFailure(ApiErrorKind.transport);
      _status = ProfileScreenStatus.failed;
      notifyListeners();
    }
  }

  /// Returns false on server validation/conflict; never auto-replays a mutation.
  Future<bool> save(ProfileDraft draft, {ProfilePhotoUpload? photo}) async {
    if (_disposed ||
        _saving ||
        (_status != ProfileScreenStatus.ready &&
            _status != ProfileScreenStatus.missing)) {
      return false;
    }
    try {
      draft.toJson(rowVersion: _profile?.rowVersion);
    } on FormatException {
      _failure = const ApiFailure(ApiErrorKind.invalidRequest);
      notifyListeners();
      return false;
    }
    _saving = true;
    _failure = null;
    notifyListeners();
    try {
      final previous = _profile;
      final next = previous == null
          ? await _actions.create(draft)
          : await _actions.update(draft, previous.rowVersion);
      if (_disposed) return false;
      _profile = next;
      _status = ProfileScreenStatus.ready;
      if (photo != null) {
        // The profile must exist before its picture can be stored.
        await _actions.uploadPhoto(
          photo.bytes,
          photo.fileName,
          photo.contentType,
        );
        if (_disposed) return false;
        _profile = await _actions.getProfile();
      }
      return true;
    } on ApiFailure catch (failure) {
      if (!_disposed) _failure = failure;
      return false;
    } on Object {
      if (!_disposed) _failure = const ApiFailure(ApiErrorKind.transport);
      return false;
    } finally {
      if (!_disposed) {
        _saving = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadPreferences() async {
    if (_disposed || _saving) return;
    try {
      final result = await _actions.getPreferences();
      if (_disposed) return;
      _preferences = result;
      _failure = null;
      notifyListeners();
    } on ApiFailure catch (failure) {
      if (_disposed) return;
      // New accounts have no saved preferences until the first save; show
      // the defaults instead of an error.
      _failure = failure.statusCode == 404 ? null : failure;
      notifyListeners();
    } on Object {
      if (_disposed) return;
      _failure = const ApiFailure(ApiErrorKind.transport);
      notifyListeners();
    }
  }

  Future<bool> savePreferences(String language, String theme) async {
    if (_disposed ||
        _saving ||
        !RegExp(r'^[a-zA-Z]{2,8}(?:-[a-zA-Z0-9]{1,8})?$').hasMatch(language) ||
        language.length > 10 ||
        !const {'System', 'Light', 'Dark'}.contains(theme)) {
      return false;
    }
    _saving = true;
    _failure = null;
    notifyListeners();
    try {
      final value = await _actions.savePreferences(language, theme);
      if (_disposed) return false;
      _preferences = value;
      return true;
    } on ApiFailure catch (failure) {
      if (!_disposed) _failure = failure;
      return false;
    } on Object {
      if (!_disposed) _failure = const ApiFailure(ApiErrorKind.transport);
      return false;
    } finally {
      if (!_disposed) {
        _saving = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _disposed = true;
    super.dispose();
  }
}
