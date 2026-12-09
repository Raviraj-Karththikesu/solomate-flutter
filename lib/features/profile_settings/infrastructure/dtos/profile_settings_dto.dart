import '../../domain/entities/profile_details.dart';
import '../../domain/entities/traveler_preferences.dart';

/// Reads `ApiResponse<T>` envelopes from the approved /api/v1/me contract.
abstract final class ProfileSettingsDto {
  static final _guid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static Map<String, Object?> _object(Object? raw) {
    if (raw is! Map) throw const FormatException('Expected JSON object.');
    final result = <String, Object?>{};
    for (final entry in raw.entries) {
      if (entry.key is! String) {
        throw const FormatException('Invalid JSON object key.');
      }
      result[entry.key as String] = entry.value;
    }
    return result;
  }

  static Map<String, Object?> _data(Object? raw) {
    final envelope = _object(raw);
    if (envelope['success'] != true) {
      throw const FormatException('Unsuccessful API response.');
    }
    return _object(envelope['data']);
  }

  static String _text(Object? raw, {bool allowEmpty = false}) {
    if (raw is! String || (!allowEmpty && raw.trim().isEmpty)) {
      throw const FormatException('Expected valid string.');
    }
    return raw;
  }

  static String? _optionalText(Object? raw) {
    if (raw == null) return null;
    return _text(raw, allowEmpty: true);
  }

  /// An https address, or the backend's own protected photo route
  /// (`/api/v1/users/{id}/photo?v=...`), which the API returns as a path.
  static bool _isServedPhoto(String photo, Uri? uri) {
    if (uri == null) return false;
    if (uri.scheme == 'https') return true;
    return !uri.hasScheme &&
        !uri.hasAuthority &&
        !photo.startsWith('//') &&
        uri.path.startsWith('/api/v1/users/') &&
        uri.path.endsWith('/photo');
  }

  static ProfileDetails profile(Object? raw) {
    final data = _data(raw);
    final id = _text(data['userId']);
    final country = _text(data['countryCode']);
    final version = _text(data['rowVersion']);
    final verified = data['isEmailVerified'];
    final photo = _optionalText(data['photoUrl']);
    final photoUri = photo == null || photo.isEmpty
        ? null
        : Uri.tryParse(photo);
    if (!_guid.hasMatch(id) ||
        id == '00000000-0000-0000-0000-000000000000' ||
        !RegExp(r'^[A-Z]{2}$').hasMatch(country) ||
        verified is! bool ||
        version.length != 12 ||
        (photo != null &&
            photo.isNotEmpty &&
            !_isServedPhoto(photo, photoUri))) {
      throw const FormatException('Invalid profile contract.');
    }
    return ProfileDetails(
      userId: id,
      fullName: _text(data['fullName']),
      email: _text(data['email']),
      displayName: _text(data['displayName']),
      countryCode: country,
      city: _optionalText(data['city']),
      bio: _optionalText(data['bio']),
      photoUrl: photo,
      rowVersion: version,
      isEmailVerified: verified,
    );
  }

  static TravelerPreferences preferences(Object? raw) {
    final data = _data(raw);
    final language = _text(data['preferredLanguageCode']);
    final theme = _text(data['theme']);
    final rawDate = _text(data['updatedAtUtc']);
    final date = DateTime.tryParse(rawDate);
    if (!RegExp(r'^[a-zA-Z]{2,8}(?:-[a-zA-Z0-9]{1,8})?$').hasMatch(language) ||
        language.length > 10 ||
        !const {'System', 'Light', 'Dark'}.contains(theme) ||
        date == null ||
        !date.isUtc) {
      throw const FormatException('Invalid preferences contract.');
    }
    return TravelerPreferences(
      preferredLanguageCode: language,
      theme: theme,
      updatedAtUtc: date,
    );
  }

  static bool helpingMode(Object? raw) {
    final data = _data(raw);
    if (data['enabled'] is! bool) {
      throw const FormatException('Invalid Helping Mode response.');
    }
    return data['enabled']! as bool;
  }
}
