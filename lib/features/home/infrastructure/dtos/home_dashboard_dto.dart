import '../../domain/entities/home_dashboard.dart';

/// Decodes the verified backend's `ApiResponse<HomeDashboardResponse>` contract.
/// Reject invalid payloads rather than displaying fabricated dashboard values.
abstract final class HomeDashboardDto {
  static final RegExp _guid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );
  static final RegExp _dateOnly = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static Map<String, dynamic> _asObject(Object? value) {
    if (value is! Map) {
      throw const FormatException('Expected object.');
    }
    final result = <String, dynamic>{};
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw const FormatException('Expected string object keys.');
      }
      result[entry.key as String] = entry.value;
    }
    return result;
  }

  static String _requiredText(Object? value) {
    if (value is! String || value.trim().isEmpty || value != value.trim()) {
      throw const FormatException('Missing or invalid text.');
    }
    return value;
  }

  static String _requiredGuid(Object? value) {
    final id = _requiredText(value);
    if (!_guid.hasMatch(id) || id == '00000000-0000-0000-0000-000000000000') {
      throw const FormatException('Missing or invalid identifier.');
    }
    return id;
  }

  static DateTime _requiredDate(Object? value) {
    if (value is! String || !_dateOnly.hasMatch(value)) {
      throw const FormatException('Expected an ISO date.');
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null || parsed.toIso8601String().substring(0, 10) != value) {
      throw const FormatException('Invalid calendar date.');
    }
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }

  static HomeDashboard decode(Object? response) {
    final envelope = _asObject(response);
    if (envelope['success'] != true) {
      throw const FormatException('Unsuccessful dashboard envelope.');
    }
    final data = _asObject(envelope['data']);
    final travelerJson = _asObject(data['traveler']);
    final photo = travelerJson['photoUrl'];
    if (photo != null && photo is! String) {
      throw const FormatException('Invalid photo metadata.');
    }

    final traveler = HomeTraveler(
      userId: _requiredGuid(travelerJson['userId']),
      fullName: _requiredText(travelerJson['fullName']),
      photoUrl: photo as String?,
    );

    // Both the explicit null and an omitted field mean unavailable.
    final rawTrips = data['upcomingTrips'];
    if (rawTrips == null) {
      return HomeDashboard(traveler: traveler, upcomingTrips: null);
    }
    if (rawTrips is! List) {
      throw const FormatException('Invalid upcoming trips collection.');
    }

    final trips = <HomeUpcomingTrip>[];
    for (final raw in rawTrips) {
      final item = _asObject(raw);
      final startDate = _requiredDate(item['startDate']);
      final endDate = _requiredDate(item['endDate']);
      if (endDate.isBefore(startDate)) {
        throw const FormatException('Trip end precedes start.');
      }
      trips.add(
        HomeUpcomingTrip(
          tripId: _requiredGuid(item['tripId']),
          tripName: _requiredText(item['tripName']),
          startDate: startDate,
          endDate: endDate,
        ),
      );
    }
    return HomeDashboard(
      traveler: traveler,
      upcomingTrips: List<HomeUpcomingTrip>.unmodifiable(trips),
    );
  }
}
