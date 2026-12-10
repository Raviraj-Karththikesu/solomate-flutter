import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_transport.dart';
import '../../../shared/api/json_reader.dart';
import '../domain/trip_models.dart';

/// Trip Planning over the shared protected [ApiClient]. Never attaches a token
/// itself and never creates a second HTTP client.
final class TripPlanningApiRepository {
  const TripPlanningApiRepository(this._api);

  final ApiClient _api;

  Future<Map<String, Object?>> popularDestinations() async {
    return Json.map(await _api.request(
      ApiMethod.get, const ['v1', 'attractions', 'popular'],
    ));
  }

  Future<List<CatalogueItem>> districts() => _catalogue('districts');

  Future<List<CatalogueItem>> interests() => _catalogue('interests');

  Future<List<CatalogueItem>> _catalogue(String name) async {
    final body = await _api.request(ApiMethod.get, ['v1', name]);

    return Json.listOf(
      body,
      (json) => CatalogueItem(
        id: Json.string(json, 'id'),
        name: Json.text(json, 'name'),
      ),
    );
  }

  Future<List<Attraction>> searchAttractions({
    required String districtId,
    required TripAnchor origin,
    double radiusKm = 400,
    String? search,
    bool allPages = false,
  }) async {
    final items = <String, Attraction>{};
    const pageSize = 100;
    for (var page = 1; ; page++) {
      final body = await _api.request(
      ApiMethod.get,
      const ['v1', 'attractions'],
      query: {
        'DistrictId': districtId,
        'StartLat': origin.latitude.toString(),
        'StartLng': origin.longitude.toString(),
        'RadiusKm': radiusKm.toString(),
        'PageSize': '$pageSize',
        'Page': '$page',
        if (search != null && search.trim().isNotEmpty) 'Search': search.trim(),
      },
    );

      final json = Json.map(body);
      final batch = Json.listOf(json['items'], _attraction);
      final previousCount = items.length;
      for (final item in batch) {
        items[item.attractionId] = item;
      }
      final total = json['totalCount'];
      if (!allPages || batch.length < pageSize || items.length == previousCount ||
          (total is num && items.length >= total)) break;
    }
    return items.values.toList(growable: false);
  }

  Future<Map<String, Object?>> discoverPlaces({
    required String districtId,
    required TripAnchor origin,
    required double radiusKm,
    String? interestId,
    String? pageToken,
    String? search,
    bool recommended = false,
  }) async {
    return Json.map(await _api.request(
      ApiMethod.get,
      const ['v1', 'attractions', 'discover'],
      query: {
        'districtId': districtId,
        'startLat': origin.latitude.toString(),
        'startLng': origin.longitude.toString(),
        'radiusKm': radiusKm.toString(),
        if (interestId != null) 'interestId': interestId,
        if (pageToken != null) 'pageToken': pageToken,
        if (recommended) 'recommended': 'true',
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    ));
  }

  /// Immediate-use photo and attribution for a public catalogue attraction.
  Future<Map<String, Object?>> cataloguePhoto(String attractionId) async {
    return Json.map(await _api.request(
      ApiMethod.get, ['v1', 'attractions', attractionId, 'photo'],
    ));
  }

  /// Detail-only request; not used during place discovery or trip writes.
  Future<Map<String, Object?>> visitorDetails(String placeId) async {
    return Json.map(await _api.request(
      ApiMethod.get, const ['v1', 'attractions', 'discover', 'details'],
      query: {'placeId': placeId},
    ));
  }

  Future<String?> discoverPhoto(String name) async {
    final body = await _api.request(ApiMethod.get,
      const ['v1', 'attractions', 'discover', 'photo'], query: {'name': name});
    return Json.stringOrNull(Json.map(body), 'photoUri');
  }

  Future<List<TripListItem>> trips() async {
    // Read every server page so My Trips counts are not limited to the first 50.
    final items = <String, TripListItem>{};
    const pageSize = 50;
    for (var page = 1; ; page++) {
      final body = await _api.request(
        ApiMethod.get,
        const ['v1', 'trips'],
        query: {'PageSize': '$pageSize', 'Page': '$page'},
      );
      final json = Json.map(body);
      final batch = Json.listOf(json['items'], (json) {
      return TripListItem(
        tripId: Json.string(json, 'tripId'),
        title: Json.text(json, 'title'),
        districtName: Json.text(json, 'districtName'),
        startDate: Json.date(json, 'startDate') ?? DateTime.now(),
        endDate: Json.date(json, 'endDate') ?? DateTime.now(),
        status: Json.text(json, 'status'),
        totalDays: Json.integer(json, 'totalDays'),
        totalStops: Json.integer(json, 'totalStops'),
        createdAtUtc: DateTime.tryParse(
          Json.stringOrNull(json, 'createdAtUtc') ?? '',
        )?.toUtc(),
        updatedAtUtc: DateTime.tryParse(
          Json.stringOrNull(json, 'updatedAtUtc') ?? '',
        )?.toUtc(),
        totalDistanceMeters: Json.integerOrNull(json, 'totalDistanceMeters'),
        totalTravelDurationSeconds: Json.integerOrNull(
          json,
          'totalTravelDurationSeconds',
        ),
      );
      });
      final previousCount = items.length;
      for (final trip in batch) {
        items[trip.tripId] = trip;
      }
      if (batch.isEmpty || items.length == previousCount ||
          json['hasNextPage'] == false ||
          (json['hasNextPage'] == null && batch.length < pageSize)) {
        break;
      }
    }
    return items.values.toList(growable: false);
  }

  Future<TripDetails> trip(String tripId) async {
    final json = Json.map(
      await _api.request(ApiMethod.get, ['v1', 'trips', tripId]),
    );

    return _details(json);
  }

  Future<RouteEstimate> estimate({
    required String districtId,
    required TripAnchor start,
    required TripAnchor destination,
    required DateTime startDate,
    required DateTime endDate,
    required List<DraftStop> stops,
  }) async {
    final Object? body;
    try {
      body = await _estimateRequest(
        districtId: districtId,
        start: start,
        destination: destination,
        startDate: startDate,
        endDate: endDate,
        stops: stops,
      );
    } on ApiFailure catch (failure) {
      // The server answers 422 when the route exists but the stops cannot be
      // scheduled inside the chosen dates, and still returns the route. Keep it
      // so the traveler sees why, instead of a generic error.
      final payload = failure.payload;
      if (failure.statusCode == 422 &&
          payload is Map<String, Object?> &&
          payload['routeStatus'] is String) {
        return _estimate(payload);
      }
      rethrow;
    }

    return _estimate(Json.map(body));
  }

  Future<Object?> _estimateRequest({
    required String districtId,
    required TripAnchor start,
    required TripAnchor destination,
    required DateTime startDate,
    required DateTime endDate,
    required List<DraftStop> stops,
  }) {
    return _api.request(
      ApiMethod.post,
      const ['v1', 'trips', 'route-estimates'],
      body: {
        'districtId': districtId,
        'origin': _location(start),
        'destination': _location(destination),
        'startDate': _day(startDate),
        'endDate': _day(endDate),
        'travelMode': 'DRIVE',
        'stops': [
          for (final stop in stops)
            {
              'attractionId': stop.attraction.attractionId,
              if (stop.attraction.googlePlaceId != null)
                'googlePlaceId': stop.attraction.googlePlaceId,
              'visitMinutes': stop.visitMinutes,
            },
        ],
        'preserveManualOrder': true,
      },
    );
  }

  /// The server answers a create with the new id and row version only, so the
  /// saved trip is read back to show exactly what it stored.
  Future<TripDetails> create(TripSavePlan plan) async {
    final body = Json.map(
      await _api.request(ApiMethod.post, const [
        'v1',
        'trips',
      ], body: plan.toJson()),
    );

    return trip(Json.string(body, 'tripId'));
  }

  Future<void> update(
    String tripId,
    TripSavePlan plan,
    String rowVersion,
  ) async {
    await _api.request(
      ApiMethod.put,
      ['v1', 'trips', tripId],
      body: {...plan.toJson(), 'rowVersion': rowVersion},
    );
  }

  Future<String> saveStopProgress(String tripId, String stopId, String status, String rowVersion) async {
    final body = Json.map(await _api.request(ApiMethod.put,
      ['v1', 'trips', tripId, 'stops', stopId, 'progress'],
      body: {'status': status, 'rowVersion': rowVersion},
    ));
    return Json.string(body, 'rowVersion');
  }

  Future<void> start(String tripId, String rowVersion) =>
      _lifecycle('start', tripId, rowVersion);

  Future<void> complete(String tripId, String rowVersion) =>
      _lifecycle('complete', tripId, rowVersion);

  Future<void> cancel(String tripId, String rowVersion) =>
      _lifecycle('cancel', tripId, rowVersion);

  Future<void> _lifecycle(
    String action,
    String tripId,
    String rowVersion,
  ) async {
    await _api.request(
      ApiMethod.post,
      ['v1', 'trips', tripId, action],
      body: {'rowVersion': rowVersion},
    );
  }

  Future<void> delete(String tripId, String rowVersion) async {
    await _api.request(
      ApiMethod.delete,
      ['v1', 'trips', tripId],
      body: {'rowVersion': rowVersion},
    );
  }

  static Map<String, Object?> _location(TripAnchor anchor) => {
    'source': 'manual',
    'latitude': anchor.latitude,
    'longitude': anchor.longitude,
    'gpsConsentGranted': false,
  };

  static String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  static Attraction _attraction(Map<String, Object?> json) => Attraction(
    attractionId: Json.string(json, 'attractionId'),
    districtId: Json.string(json, 'districtId'),
    name: Json.text(json, 'name'),
    description: Json.stringOrNull(json, 'description'),
    latitude: Json.number(json, 'latitude'),
    longitude: Json.number(json, 'longitude'),
    distanceKm: Json.number(json, 'distanceKm'),
    defaultVisitMinutes: Json.integerOrNull(json, 'defaultVisitMinutes'),
    openingHours:
        Json.stringOrNull(json, 'openingHours') ??
        Json.stringOrNull(json, 'hoursSource'),
    interestIds: Json.strings(json, 'interestIds'),
    imageUrl: Json.stringOrNull(json, 'imageUrl'),
    googlePlaceId: Json.stringOrNull(json, 'googlePlaceId'),
    address: Json.stringOrNull(json, 'address'),
    category: Json.stringOrNull(json, 'category'),
    photoName: _optionalMap(json['photo'])['name'] as String?,
    photoAuthors: _mapList(_optionalMap(json['photo'])['authors']),
    providerAttributions: _mapList(json['attributions']),
  );

  static Map<String, Object?> _optionalMap(Object? value) => value is Map ? Map<String, Object?>.from(value) : const {};
  static List<Map<String, Object?>> _mapList(Object? value) => value is List
      ? value.whereType<Map>().map((row) => Map<String, Object?>.from(row)).toList() : const [];

  static TripDetails _details(Map<String, Object?> json) {
    final start = Json.map(json['startPoint']);
    final destination = Json.map(json['destination']);
    final summaryValue = json['summary'];
    final summary = summaryValue is Map<String, Object?>
        ? summaryValue
        : const <String, Object?>{};

    return TripDetails(
      tripId: Json.string(json, 'tripId'),
      title: Json.text(json, 'title'),
      districtId: Json.string(json, 'districtId'),
      districtName: Json.text(json, 'districtName'),
      startName: Json.text(start, 'name'),
      startLatitude: Json.number(start, 'latitude') ?? 0,
      startLongitude: Json.number(start, 'longitude') ?? 0,
      destinationName: Json.text(destination, 'name'),
      destinationLatitude: Json.number(destination, 'latitude') ?? 0,
      destinationLongitude: Json.number(destination, 'longitude') ?? 0,
      startDate: Json.date(json, 'startDate') ?? DateTime.now(),
      endDate: Json.date(json, 'endDate') ?? DateTime.now(),
      status: Json.text(json, 'status'),
      interestIds: Json.strings(json, 'interestIds'),
      rowVersion: Json.text(json, 'rowVersion'),
      totalDistanceMeters: Json.integerOrNull(summary, 'totalDistanceMeters'),
      totalTravelDurationSeconds: Json.integerOrNull(
        summary,
        'totalTravelDurationSeconds',
      ),
      warnings: Json.strings(json, 'warnings'),
      days: Json.listOf(json['days'], (day) {
        return TripDay(
          dayNumber: Json.integer(day, 'dayNumber'),
          localDate: Json.date(day, 'localDate') ?? DateTime.now(),
          stops: Json.listOf(day['stops'], (stop) {
            return TripStop(
              tripStopId: Json.string(stop, 'tripStopId'),
              attractionId: Json.string(stop, 'attractionId'),
              attractionName: Json.text(stop, 'attractionName'),
              sortOrder: Json.integer(stop, 'sortOrder'),
              visitMinutes: Json.integer(stop, 'visitMinutes'),
              arrival: Json.date(stop, 'plannedArrivalUtc'),
              departure: Json.date(stop, 'plannedDepartureUtc'),
              notes: Json.stringOrNull(stop, 'notes'),
              stopStatus: Json.stringOrNull(stop, 'stopStatus') ?? 'Pending',
              attraction: stop['attraction'] is Map
                  ? _attraction(_optionalMap(stop['attraction']))
                  : stop['googlePlaceId'] is String ? Attraction(
                      attractionId: Json.string(stop, 'attractionId'),
                      districtId: Json.string(json, 'districtId'),
                      name: Json.text(stop, 'attractionName'),
                      googlePlaceId: stop['googlePlaceId'] as String,
                    ) : null,
            );
          }),
        );
      }),
    );
  }

  static RouteEstimate _estimate(Map<String, Object?> json) => RouteEstimate(
    routeStatus: Json.text(json, 'routeStatus'),
    itineraryStatus: json['itineraryStatus'] is String
        ? json['itineraryStatus']! as String
        : 'Complete',
    distanceMeters: Json.integerOrNull(json, 'distanceMeters'),
    durationSeconds: Json.integerOrNull(json, 'durationSeconds'),
    encodedPolyline: Json.stringOrNull(json, 'encodedPolyline'),
    calculatedAt: Json.date(json, 'calculatedAtUtc'),
    warnings: Json.strings(json, 'warnings'),
    legs: Json.listOf(json['legResults'], (leg) {
      return RouteLeg(
        legNumber: Json.integer(leg, 'legNumber'),
        status: Json.text(leg, 'status'),
        fromAttractionId: Json.stringOrNull(leg, 'fromAttractionId'),
        toAttractionId: Json.stringOrNull(leg, 'toAttractionId'),
        distanceMeters: Json.integerOrNull(leg, 'distanceMeters'),
        durationSeconds: Json.integerOrNull(leg, 'durationSeconds'),
      );
    }),
    days: Json.listOf(json['proposedDays'], (day) {
      return ProposedDay(
        dayNumber: Json.integer(day, 'dayNumber'),
        localDate: Json.date(day, 'localDate') ?? DateTime.now(),
        warnings: Json.strings(day, 'warnings'),
        stops: Json.listOf(day['stops'], (stop) {
          return ProposedStop(
            attractionId: Json.string(stop, 'attractionId'),
            attractionName: Json.text(stop, 'attractionName'),
            sortOrder: Json.integer(stop, 'sortOrder'),
            visitMinutes: Json.integer(stop, 'visitMinutes'),
            arrival: Json.date(stop, 'plannedArrivalUtc'),
            departure: Json.date(stop, 'plannedDepartureUtc'),
            warnings: Json.strings(stop, 'warnings'),
          );
        }),
      );
    }),
  );
}

/// The body for create/update: everything the server needs to save a trip.
final class TripSavePlan {
  const TripSavePlan({
    required this.title,
    required this.districtId,
    required this.start,
    required this.destination,
    required this.startDate,
    required this.endDate,
    required this.days,
    this.interestIds = const [],
    this.googlePlaceIds = const {},
  });

  final Map<String, String> googlePlaceIds;
  final String title;
  final String districtId;
  final TripAnchor start;
  final TripAnchor destination;
  final DateTime startDate;
  final DateTime endDate;
  final List<ProposedDay> days;
  final List<String> interestIds;

  Map<String, Object?> toJson() => {
    'title': title,
    'districtId': districtId,
    'startPoint': TripPlanningApiRepository._location(start),
    'destination': TripPlanningApiRepository._location(destination),
    'startDate': TripPlanningApiRepository._day(startDate),
    'endDate': TripPlanningApiRepository._day(endDate),
    'travelMode': 'DRIVE',
    'interestIds': interestIds,
    'stops': [
      for (final day in days)
        for (final stop in day.stops)
          {
            'attractionId': stop.attractionId,
            if (googlePlaceIds.containsKey(stop.attractionId)) 'googlePlaceId': googlePlaceIds[stop.attractionId],
            'dayNumber': day.dayNumber,
            'sortOrder': stop.sortOrder,
            'visitMinutes': stop.visitMinutes,
          },
    ],
  };
}
