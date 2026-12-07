import '../../domain/entities/profile_collections.dart';

/// Parses approved ASP.NET Core `ApiResponse<T>` envelopes.
abstract final class ProfileCollectionsDto {
  static final _guid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static Map<String, Object?> _object(Object? raw) {
    if (raw is! Map) throw const FormatException('Expected JSON object.');
    final out = <String, Object?>{};
    for (final entry in raw.entries) {
      if (entry.key is! String) {
        throw const FormatException('Invalid JSON key.');
      }
      out[entry.key as String] = entry.value;
    }
    return out;
  }

  static Object? _data(Object? raw) {
    final envelope = _object(raw);
    if (envelope['success'] != true || !envelope.containsKey('data')) {
      throw const FormatException('Invalid API envelope.');
    }
    return envelope['data'];
  }

  static String _text(Object? raw, {int max = 500, bool empty = false}) {
    if (raw is! String || raw.length > max || (!empty && raw.trim().isEmpty)) {
      throw const FormatException('Invalid text field.');
    }
    return raw;
  }

  static String _id(Object? raw) {
    final id = _text(raw, max: 36);
    if (!_guid.hasMatch(id) || id == '00000000-0000-0000-0000-000000000000') {
      throw const FormatException('Invalid resource identifier.');
    }
    return id;
  }

  static String validateId(String id) => _id(id);

  static List<T> _items<T>(Object? raw, T Function(Object?) read) {
    final data = _data(raw);
    if (data is! List) throw const FormatException('Expected JSON list.');
    return List<T>.unmodifiable(data.map(read));
  }

  static EmergencyContact _contact(Object? raw) {
    final data = _object(raw);
    final name = _text(data['name'], max: 120);
    final phone = _text(data['phoneNumber'], max: 30);
    final country = _text(data['countryCode'], max: 2);
    if (!RegExp(r'^(?:\+[1-9][0-9]{1,14}|[0-9]+)$').hasMatch(phone) ||
        !RegExp(r'^[A-Z]{2}$').hasMatch(country)) {
      throw const FormatException('Invalid emergency contact.');
    }
    return EmergencyContact(
      contactId: _id(data['contactId']),
      name: name,
      phoneNumber: phone,
      countryCode: country,
    );
  }

  static List<EmergencyContact> contacts(Object? raw) =>
      _items<EmergencyContact>(raw, _contact);

  static EmergencyContact contact(Object? raw) => _contact(_data(raw));

  static TravelInterest _interest(Object? raw) {
    final data = _object(raw);
    return TravelInterest(
      interestId: _id(data['interestId']),
      name: _text(data['name'], max: 120),
    );
  }

  static List<TravelInterest> interests(Object? raw) =>
      _items<TravelInterest>(raw, _interest);

  static SavedPlace _place(Object? raw) {
    final data = _object(raw);
    final description = data['description'];
    final active = data['isActive'];
    if (description != null && description is! String || active is! bool) {
      throw const FormatException('Invalid saved place.');
    }
    return SavedPlace(
      attractionId: _id(data['attractionId']),
      districtId: _id(data['districtId']),
      name: _text(data['name'], max: 200),
      description: description as String?,
      isActive: active,
    );
  }

  static List<SavedPlace> savedPlaces(Object? raw) =>
      _items<SavedPlace>(raw, _place);

  static SavedPlace savedPlace(Object? raw) => _place(_data(raw));

  static List<String> validateInterestIds(List<String> ids) {
    final unique = <String>{};
    for (final id in ids) {
      final canonical = _id(id).toLowerCase();
      if (!unique.add(canonical)) {
        throw const FormatException('Duplicate interest identifiers.');
      }
    }
    return List<String>.unmodifiable(ids);
  }
}
