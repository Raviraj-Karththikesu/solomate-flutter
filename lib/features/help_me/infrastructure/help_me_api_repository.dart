import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_transport.dart';
import '../../../shared/api/json_reader.dart';
import '../../../shared/api/uuid.dart';
import '../domain/help_location.dart';
import '../domain/help_models.dart';

/// HelpMe over the shared protected [ApiClient]. Every mutation carries a fresh
/// idempotency key and the version the user last saw.
final class HelpMeApiRepository {
  const HelpMeApiRepository(this._api);

  final ApiClient _api;

  // ---- Reference ------------------------------------------------------------

  Future<HelpCategories> categories() async {
    final json = Json.map(
      await _api.request(ApiMethod.get, const ['v1', 'help', 'categories']),
    );

    return HelpCategories(
      categories: Json.strings(json, 'categories'),
      urgencies: Json.strings(json, 'urgencies'),
    );
  }

  // ---- Requester ------------------------------------------------------------

  Future<List<HelpRequest>> myRequests() async {
    final body = await _api.request(ApiMethod.get, const [
      'v1',
      'help-requests',
      'mine',
    ]);

    return Json.listOf(body, _request);
  }

  Future<HelpRequest> request(String requestId) async => _request(
    Json.map(
      await _api.request(ApiMethod.get, ['v1', 'help-requests', requestId]),
    ),
  );

  /// Creates a request. [location] is a real GPS reading or a place the traveler
  /// picked; it is sent only with their explicit consent, and the capture time is
  /// the reading's own.
  Future<HelpRequest> create({
    required String categoryCode,
    required String urgency,
    required String details,
    required HelpLocation location,
    required bool shareLocation,
  }) async {
    return _request(
      Json.map(
        await _api.request(
          ApiMethod.post,
          const ['v1', 'help-requests'],
          body: {
            'categoryCode': categoryCode,
            'urgency': urgency,
            'details': details.trim(),
            'locationLabel': location.label,
            'latitude': location.latitude,
            'longitude': location.longitude,
            'locationCapturedAt': location.capturedAt.toIso8601String(),
            'locationSharingConsent': shareLocation,
            'idempotencyKey': newUuid(),
          },
        ),
      ),
    );
  }

  Future<HelpRequest> cancel(HelpRequest request, {String? reason}) async {
    return _request(
      Json.map(
        await _api.request(
          ApiMethod.post,
          ['v1', 'help-requests', request.requestId, 'cancel'],
          body: {
            'reason': ?reason,
            'expectedVersion': request.version,
            'idempotencyKey': newUuid(),
          },
        ),
      ),
    );
  }

  Future<HelpRequest> complete(HelpRequest request) async {
    return _request(
      Json.map(
        await _api.request(
          ApiMethod.post,
          ['v1', 'help-requests', request.requestId, 'complete'],
          body: {
            'expectedVersion': request.version,
            'idempotencyKey': newUuid(),
          },
        ),
      ),
    );
  }

  Future<void> submitFeedback(
    String requestId,
    int stars,
    String? comment,
  ) async {
    await _api.request(
      ApiMethod.post,
      ['v1', 'help-requests', requestId, 'feedback'],
      body: {
        'stars': stars,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
        'idempotencyKey': newUuid(),
      },
    );
  }

  /// True once feedback exists for the request.
  Future<bool> hasFeedback(String requestId) async {
    try {
      await _api.request(ApiMethod.get, [
        'v1',
        'help-requests',
        requestId,
        'feedback',
      ]);
      return true;
    } on ApiFailure catch (error) {
      if (error.kind == ApiErrorKind.notFound) return false;
      rethrow;
    }
  }

  /// Recent completed assignments and ratings for the signed-in helper only.
  Future<List<Map<String, Object?>>> completedAssistance() async {
    final body = await _api.request(ApiMethod.get, const [
      'v1', 'helpers', 'completed-assistance',
    ]);
    return Json.listOf(body, (json) => json);
  }

  /// The signed-in traveler's average star rating from people they helped.
  /// Null when the server does not offer it yet (older backend).
  Future<HelperRating?> ratingSummary() async {
    try {
      final json = Json.map(
        await _api.request(ApiMethod.get, const [
          'v1', 'helpers', 'rating-summary',
        ]),
      );
      return HelperRating(
        averageStars: Json.number(json, 'averageStars'),
        ratingCount: Json.integerOrNull(json, 'ratingCount') ?? 0,
      );
    } on ApiFailure catch (error) {
      if (error.kind == ApiErrorKind.notFound) return null;
      rethrow;
    }
  }

  // ---- Helper ---------------------------------------------------------------

  Future<HelpingMode> helpingMode() async {
    final json = Json.map(
      await _api.request(ApiMethod.get, const [
        'v1',
        'helpers',
        'helping-mode',
      ]),
    );

    return _mode(json);
  }

  Future<HelpingMode> setHelpingMode(HelpingMode current, bool enabled) async {
    return _mode(
      Json.map(
        await _api.request(
          ApiMethod.put,
          const ['v1', 'helpers', 'helping-mode'],
          body: {
            'enabled': enabled,
            'expectedVersion': current.version,
            'idempotencyKey': newUuid(),
          },
        ),
      ),
    );
  }

  Future<HelperAvailability> availability() async => _availability(
    Json.map(
      await _api.request(ApiMethod.get, const [
        'v1',
        'helpers',
        'availability',
      ]),
    ),
  );

  Future<HelperAvailability> setAvailability(
    HelperAvailability current, {
    required bool isAvailable,
    HelpLocation? location,
    required bool shareLocation,
    bool showApproximateArea = false,
  }) async {
    if (isAvailable && (location == null || !shareLocation)) {
      throw ArgumentError('Availability requires a consented location.');
    }
    return _availability(
      Json.map(
        await _api.request(
          ApiMethod.put,
          const ['v1', 'helpers', 'availability'],
          body: {
            'isAvailable': isAvailable,
            'showApproximateArea': isAvailable && shareLocation && showApproximateArea,
            if (isAvailable && location != null) ...{
              'latitude': location.latitude,
              'longitude': location.longitude,
              'locationCapturedAt': location.capturedAt.toIso8601String(),
            },
            'locationSharingConsent': isAvailable && shareLocation,
            'expectedVersion': current.version,
            'idempotencyKey': newUuid(),
          },
        ),
      ),
    );
  }

  Future<List<String>> skills() async => Json.strings(
    Json.map(
      await _api.request(ApiMethod.get, const ['v1', 'helpers', 'skills']),
    ),
    'categoryCodes',
  );

  Future<List<String>> setSkills(List<String> codes) async => Json.strings(
    Json.map(
      await _api.request(
        ApiMethod.put,
        const ['v1', 'helpers', 'skills'],
        body: {'categoryCodes': codes, 'idempotencyKey': newUuid()},
      ),
    ),
    'categoryCodes',
  );

  Future<List<HelpOffer>> offers() async {
    final body = await _api.request(ApiMethod.get, const [
      'v1',
      'help-offers',
      'mine',
    ]);

    return Json.listOf(body, (json) {
      return HelpOffer(
        offerId: Json.string(json, 'offerId'),
        requestId: Json.string(json, 'requestId'),
        categoryCode: Json.text(json, 'categoryCode'),
        urgency: Json.text(json, 'urgency'),
        locationLabel: Json.stringOrNull(json, 'approximateLocationLabel'),
        status: Json.integer(json, 'status'),
        sentAt: Json.date(json, 'sentAt') ?? DateTime.now(),
        expiresAt: Json.date(json, 'expiresAt') ?? DateTime.now(),
        version: Json.text(json, 'version'),
      );
    });
  }

  Future<void> respond(HelpOffer offer, {required bool accept}) async {
    await _api.request(
      ApiMethod.post,
      ['v1', 'help-offers', offer.offerId, accept ? 'accept' : 'decline'],
      body: {'expectedVersion': offer.version, 'idempotencyKey': newUuid()},
    );
  }

  Future<List<HelpAssignment>> myAssignments() async {
    final body = await _api.request(ApiMethod.get, const [
      'v1',
      'assignments',
      'mine',
    ]);

    return Json.listOf(body, _assignment);
  }

  Future<HelpAssignment> markProgress(
    HelpAssignment assignment,
    String status,
  ) async {
    return _assignment(
      Json.map(
        await _api.request(
          ApiMethod.patch,
          ['v1', 'assignments', assignment.assignmentId, 'status'],
          body: {
            'status': status,
            'expectedVersion': assignment.version,
            'idempotencyKey': newUuid(),
          },
        ),
      ),
    );
  }

  /// Helper: publishes the device position while the assignment is on the
  /// way. The server rejects it once the assignment has moved on.
  Future<void> publishTracking({
    required String assignmentId,
    required double latitude,
    required double longitude,
    double? accuracyMeters,
    double? headingDegrees,
    int? remainingMeters,
    int? remainingSeconds,
    String? routePolyline,
    int? routeDistanceMeters,
  }) async {
    await _api.request(
      ApiMethod.put,
      ['v1', 'assignments', assignmentId, 'tracking'],
      body: {
        'latitude': latitude,
        'longitude': longitude,
        'accuracyMeters': ?accuracyMeters,
        'headingDegrees': ?headingDegrees,
        'remainingMeters': ?remainingMeters,
        'remainingSeconds': ?remainingSeconds,
        'routePolyline': ?routePolyline,
        'routeDistanceMeters': ?routeDistanceMeters,
      },
    );
  }

  /// Helper: one assignment, to follow its status (for example a cancellation).
  Future<HelpAssignment> assignment(String assignmentId) async => _assignment(
    Json.map(
      await _api.request(ApiMethod.get, ['v1', 'assignments', assignmentId]),
    ),
  );

  /// Assigned helper only: the traveler's exact point to navigate to, while
  /// assigned or on the way and only with the traveler's consent.
  Future<HelpDestination> destination(String assignmentId) async {
    final json = Json.map(
      await _api.request(ApiMethod.get, [
        'v1',
        'assignments',
        assignmentId,
        'destination',
      ]),
    );

    return HelpDestination(
      latitude: _num(json['latitude']) ?? 0,
      longitude: _num(json['longitude']) ?? 0,
      label: Json.stringOrNull(json, 'locationLabel'),
    );
  }

  /// Helper or requester: the latest position while the helper is on the way.
  Future<HelpTracking> tracking(String assignmentId) async {
    final json = Json.map(
      await _api.request(ApiMethod.get, [
        'v1',
        'assignments',
        assignmentId,
        'tracking',
      ]),
    );

    return HelpTracking(
      active: Json.boolean(json, 'active'),
      status: Json.text(json, 'status'),
      latitude: _num(json['latitude']),
      longitude: _num(json['longitude']),
      updatedAt: Json.date(json, 'updatedAt'),
      isStale: Json.boolean(json, 'isStale'),
      remainingMeters: Json.integerOrNull(json, 'remainingMeters'),
      remainingSeconds: Json.integerOrNull(json, 'remainingSeconds'),
      estimatedArrival: Json.date(json, 'estimatedArrivalUtc'),
      routePolyline: Json.stringOrNull(json, 'routePolyline'),
    );
  }

  static double? _num(Object? value) => value is num ? value.toDouble() : null;

  Future<void> withdraw(HelpAssignment assignment, {String? reason}) async {
    await _api.request(
      ApiMethod.post,
      ['v1', 'assignments', assignment.assignmentId, 'withdraw'],
      body: {
        'reason': ?reason,
        'expectedVersion': assignment.version,
        'idempotencyKey': newUuid(),
      },
    );
  }

  Future<void> hideHelperArea() async { await _api.request(ApiMethod.delete, const ['v1', 'helpers', 'area']); }

  Future<Map<String, Object?>> nearbyMap(String requestId) async => Json.map(
    await _api.request(ApiMethod.get, ['v1', 'help-requests', requestId, 'nearby-map']),
  );

  Future<Map<String, Object?>?> requesterPosition(String assignmentId) async {
    final response = Json.map(await _api.request(ApiMethod.get, ['v1', 'assignments', assignmentId, 'requester-position']));
    final position = response['position'];
    return position == null ? null : Json.map(position);
  }

  Future<void> shareRequesterPosition(String assignmentId, {required bool enabled,
    double? latitude, double? longitude, double? accuracy, DateTime? capturedAt}) async {
    await _api.request(ApiMethod.put, ['v1', 'assignments', assignmentId, 'requester-position'], body: {
      'enabled': enabled,
      if (enabled) ...{
        'latitude': latitude, 'longitude': longitude, 'accuracyMeters': accuracy,
        'capturedAt': capturedAt?.toUtc().toIso8601String(), 'allowGoogleNavigation': true,
      },
    });
  }

  // ---- Emergency ------------------------------------------------------------

  /// Verified emergency numbers. The server answers 503 until an official,
  /// verified directory is configured; nothing is ever invented here.
  Future<List<Map<String, Object?>>> emergencyDirectory(String country) async {
    final body = await _api.request(
      ApiMethod.get,
      const ['v1', 'emergency-contacts'],
      query: {'country': country},
    );

    return Json.list(body).map(Json.map).map((item) => <String, Object?>{
      ...item,
      'name': item['serviceName'] ?? item['name'],
      'phoneNumber': item['phone'] ?? item['phoneNumber'],
    }).toList(growable: false);
  }

  // ---- Mapping --------------------------------------------------------------

  static HelpingMode _mode(Map<String, Object?> json) => HelpingMode(
    enabled: Json.boolean(json, 'enabled'),
    isAvailable: Json.boolean(json, 'isAvailable'),
    hasActiveAssignment: Json.boolean(json, 'hasActiveAssignment'),
    version: Json.text(json, 'version'),
  );

  static HelperAvailability _availability(Map<String, Object?> json) =>
      HelperAvailability(
        isAvailable: Json.boolean(json, 'isAvailable'),
        hasUsableLocation: Json.boolean(json, 'hasUsableLocation'),
        lastAvailabilityAt: Json.date(json, 'lastAvailabilityAt'),
        version: Json.text(json, 'version'),
      );

  static HelpAssignment _assignment(Map<String, Object?> json) =>
      HelpAssignment(
        assignmentId: Json.string(json, 'assignmentId'),
        requestId: Json.string(json, 'requestId'),
        helperName: Json.text(json, 'helperDisplayName'),
        helperUserId: Json.stringOrNull(json, 'helperUserId'),
        status: Json.integer(json, 'status'),
        version: Json.text(json, 'version'),
        assignedAt: Json.date(json, 'assignedAt'),
      );

  static HelpRequest _request(Map<String, Object?> json) {
    final assignment = json['assignment'];
    final location = json['location'];

    return HelpRequest(
      requestId: Json.string(json, 'requestId'),
      categoryCode: Json.text(json, 'categoryCode'),
      urgency: Json.text(json, 'urgency'),
      details: Json.text(json, 'details'),
      status: Json.integer(json, 'status'),
      createdAt: Json.date(json, 'createdAt') ?? DateTime.now(),
      expiresAt: Json.date(json, 'expiresAt'),
      version: Json.text(json, 'version'),
      locationLabel: location is Map<String, Object?>
          ? Json.stringOrNull(location, 'locationLabel')
          : null,
      assignment: assignment is Map<String, Object?>
          ? _assignment(assignment)
          : null,
    );
  }
}
