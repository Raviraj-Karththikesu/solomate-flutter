import '../../../shared/api/json_reader.dart';

final class MatchTrip {
  const MatchTrip(this.id, this.title, this.district, this.start, this.end);
  final String id, title, district, start, end;
  factory MatchTrip.fromJson(Map<String, Object?> json) => MatchTrip(
    Json.string(json, 'tripId'), Json.string(json, 'title'),
    Json.string(json, 'district'), Json.string(json, 'startDate'),
    Json.string(json, 'endDate'),
  );
}

final class TripMatchState {
  const TripMatchState(this.trips, this.discoveryEnabled, this.sharedTripId, this.expiresAt);
  final List<MatchTrip> trips;
  final bool discoveryEnabled;
  final String? sharedTripId;
  final DateTime? expiresAt;
  factory TripMatchState.fromJson(Object? body) {
    final json = Json.map(body);
    return TripMatchState(Json.listOf(json['trips'], MatchTrip.fromJson),
      Json.boolean(json, 'discoveryEnabled'), Json.stringOrNull(json, 'sharedTripId'),
      Json.date(json, 'expiresAt'));
  }
}

final class TripMatchTraveler {
  const TripMatchTraveler(this.id, this.name, this.country, this.verified,
      this.score, this.sharedInterests, this.sharedAttractions);
  final String id, name, country;
  final bool verified;
  final int score, sharedInterests, sharedAttractions;
  factory TripMatchTraveler.fromJson(Map<String, Object?> json) => TripMatchTraveler(
    Json.string(json, 'userId'), Json.string(json, 'fullName'),
    Json.string(json, 'country'), Json.boolean(json, 'emailVerified'),
    Json.integer(json, 'score'), Json.integer(json, 'sharedInterestCount'),
    Json.integer(json, 'sharedAttractionCount'));
}

final class TripMatchResults {
  const TripMatchResults(this.tripId, this.travelers, this.hasMore);
  final String tripId;
  final List<TripMatchTraveler> travelers;
  final bool hasMore;
  factory TripMatchResults.fromJson(Object? body) {
    final json = Json.map(body);
    return TripMatchResults(Json.string(json, 'tripId'),
      Json.listOf(json['travelers'], TripMatchTraveler.fromJson),
      Json.boolean(json, 'hasMore'));
  }
}
