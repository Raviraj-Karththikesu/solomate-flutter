import 'dart:convert';
import 'dart:typed_data';

import '../../../core/errors/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_transport.dart';
import '../../../shared/api/json_reader.dart';
import '../../../shared/api/uuid.dart';
import '../domain/connect_models.dart';
import '../domain/near_me_live_traveler.dart';
import '../domain/trip_match_models.dart';
import '../domain/near_me_models.dart';
import '../../trip_planning/domain/trip_models.dart';
import '../../trip_planning/infrastructure/trip_planning_api_repository.dart';

/// Connect Me over the shared protected [ApiClient].
final class ConnectMeApiRepository {
  // Direct meeting: recipient explicitly shares a fixed, expiring GPS point.
  Future<List<Map<String, dynamic>>> meetings() async =>
      (await _api.request(ApiMethod.get, [..._base, 'meetings']) as List)
          .map((x) => Map<String, dynamic>.from(x as Map)).toList();

  Future<void> createMeeting(String travelerId) async {
    await _api.request(ApiMethod.post, [..._base, 'meetings'], body: {
      'travelerId': travelerId,
    });
  }

  Future<void> acceptDirectMeeting(String id, {required double latitude,
      required double longitude, required double accuracyMeters,
      required DateTime capturedAt, required bool allowInAppRouting}) async {
    await _api.request(ApiMethod.post, [..._base, 'meetings', id, 'accept'], body: {
      'shareMeetingPoint': true, 'allowExternalDirections': false,
      'allowInAppRouting': allowInAppRouting,
      'allowNativeNavigation': allowInAppRouting,
      'latitude': latitude, 'longitude': longitude, 'accuracyMeters': accuracyMeters,
      'capturedAtUtc': capturedAt.toUtc().toIso8601String(),
    });
  }

  Future<void> changeMeeting(String id, String operation) async {
    await _api.request(ApiMethod.post, [..._base, 'meetings', id, 'state', operation]);
  }

  Future<Map<String, dynamic>> meetingRoadRoute(String id, {
    required double latitude, required double longitude, required double accuracyMeters,
    required DateTime capturedAt, required String travelMode,
  }) async => Map<String, dynamic>.from(await _api.request(
    ApiMethod.post, [..._base, 'meetings', id, 'route'], body: {
      'latitude': latitude, 'longitude': longitude, 'accuracyMeters': accuracyMeters,
      'capturedAtUtc': capturedAt.toUtc().toIso8601String(), 'travelMode': travelMode,
      'shareOriginWithGoogle': true,
    }) as Map);

  // ---- Opt-in foreground live map ------------------------------------------

  Future<List<NearMeLiveTraveler>> updateNearMeLive({
    required String sessionId,
    required double latitude,
    required double longitude,
    required double accuracyMeters,
    required double radiusKm,
  }) async {
    final json = Json.map(await _api.request(
      ApiMethod.put, [..._base, 'near-me', 'live'],
      body: {
        'sessionId': sessionId,
        'sharePreciseLocation': true,
        'latitude': latitude,
        'longitude': longitude,
        'accuracyMeters': accuracyMeters,
        'radiusKm': radiusKm,
      },
    ));
    return Json.listOf(json['travelers'], NearMeLiveTraveler.fromJson);
  }

  Future<void> stopNearMeLive(String sessionId) async {
    await _api.request(ApiMethod.delete, [..._base, 'near-me', 'live', sessionId]);
  }


  const ConnectMeApiRepository(this._api);

  final ApiClient _api;

  static const _base = ['v1', 'connect-me'];

  // ---- Discovery ------------------------------------------------------------

  Future<DiscoveryPreferences> discoveryPreferences() async => _prefs(
    await _api.request(ApiMethod.get, [..._base, 'discovery-preferences']),
  );

  Future<DiscoveryPreferences> setDiscoveryPreferences(
    DiscoveryPreferences value,
  ) async => _prefs(
    await _api.request(
      ApiMethod.put,
      [..._base, 'discovery-preferences'],
      body: {
        'discoveryEnabled': value.discoveryEnabled,
        'showOnlineStatus': value.showOnlineStatus,
        'nearMeEnabled': value.nearMeEnabled,
      },
    ),
  );

  static DiscoveryPreferences _prefs(Object? body) {
    final json = Json.map(body);

    return DiscoveryPreferences(
      discoveryEnabled: Json.boolean(json, 'discoveryEnabled'),
      showOnlineStatus: Json.boolean(json, 'showOnlineStatus'),
      nearMeEnabled: Json.boolean(json, 'nearMeEnabled'),
    );
  }

  Future<TravelerPage> travelers({
    String? search,
    String? country,
    bool verifiedOnly = false,
    String? cursor,
  }) async {
    final json = Json.map(
      await _api.request(
        ApiMethod.get,
        [..._base, 'travelers'],
        query: {
          'Limit': '20',
          if (search != null && search.trim().isNotEmpty)
            'SearchTerm': search.trim(),
          if (country != null && country.isNotEmpty) 'Country': country,
          if (verifiedOnly) 'VerifiedOnly': 'true',
          'Cursor': ?cursor,
        },
      ),
    );

    return TravelerPage(
      hasMore: Json.boolean(json, 'hasMore'),
      nextCursor: Json.stringOrNull(json, 'nextCursor'),
      travelers: Json.listOf(json['travelers'], (item) {
        return DiscoveredTraveler(
          userId: Json.string(item, 'userId'),
          fullName: Json.text(item, 'fullName'),
          country: Json.stringOrNull(item, 'country'),
          interests: Json.strings(item, 'interests'),
          matchPercentage: Json.integerOrNull(item, 'matchPercentage'),
          emailVerified: Json.boolean(item, 'emailVerified'),
          connectionStatus: Json.text(item, 'connectionStatus'),
        );
      }),
    );
  }

  Future<TravelerProfile> traveler(String travelerId) async {
    final json = Json.map(
      await _api.request(ApiMethod.get, [..._base, 'travelers', travelerId]),
    );

    return TravelerProfile(
      userId: Json.string(json, 'userId'),
      fullName: Json.text(json, 'fullName'),
      country: Json.stringOrNull(json, 'country'),
      bio: Json.stringOrNull(json, 'bio'),
      interests: Json.strings(json, 'interests'),
      matchPercentage: Json.integerOrNull(json, 'matchPercentage'),
      emailVerified: Json.boolean(json, 'emailVerified'),
      connectionStatus: Json.text(json, 'connectionStatus'),
    );
  }

  Future<TripMatchState> tripMatchState() async => TripMatchState.fromJson(
    await _api.request(ApiMethod.get, [..._base, 'trip-match']),
  );

  Future<TripMatchState> enableTripMatch(String tripId) async => TripMatchState.fromJson(
    await _api.request(ApiMethod.put, [..._base, 'trip-match', 'consent'],
      body: {'tripId': tripId}),
  );

  Future<void> disableTripMatch() async {
    await _api.request(ApiMethod.delete, [..._base, 'trip-match', 'consent']);
  }

  Future<TripMatchResults> tripMatches(String tripId) async => TripMatchResults.fromJson(
    await _api.request(ApiMethod.get, [..._base, 'trip-match', tripId]),
  );

  Future<NearMeState> nearMeState() async => NearMeState.fromJson(
    await _api.request(ApiMethod.get, [..._base, 'near-me']),
  );

  Future<NearMeState> enableNearMe(NearbyArea area) async => NearMeState.fromJson(
    await _api.request(ApiMethod.put, [..._base, 'near-me', 'consent'], body: {
      'latitudeCell': area.latitudeCell, 'longitudeCell': area.longitudeCell,
    }),
  );

  Future<void> disableNearMe() async {
    await _api.request(ApiMethod.delete, [..._base, 'near-me', 'consent']);
  }

  Future<NearMeResults> nearbyTravelers() async => NearMeResults.fromJson(
    await _api.request(ApiMethod.get, [..._base, 'near-me', 'travelers']),
  );

  // ---- Requests and connections --------------------------------------------

  Future<void> sendRequest(String recipientId) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'requests'],
      body: {'recipientId': recipientId},
    );
  }

  Future<List<ConnectionRequest>> requests() async {
    final body = await _api.request(ApiMethod.get, [..._base, 'requests']);

    return Json.listOf(body, _request);
  }

  /// The traveler's "Report and Support" conversation with the SoloMate team,
  /// created on first use. Messages then use the normal chat calls.
  Future<({String connectionId, String supportUserId, String name})>
      supportConversation() async {
    final json = Json.map(
      await _api.request(ApiMethod.post, [..._base, 'support', 'conversation']),
    );

    return (
      connectionId: Json.string(json, 'connectionId'),
      supportUserId: Json.string(json, 'supportUserId'),
      name: Json.string(json, 'displayName'),
    );
  }

  Future<String> accept(ConnectionRequest request) async {
    final json = Json.map(
      await _api.request(
        ApiMethod.post,
        [..._base, 'requests', request.requestId, 'accept'],
        body: {'expectedVersion': request.version},
      ),
    );

    return Json.string(json, 'connectionId');
  }

  Future<void> decline(ConnectionRequest request) =>
      _requestAction('decline', request);

  Future<void> cancelRequest(ConnectionRequest request) =>
      _requestAction('cancel', request);

  Future<void> _requestAction(String action, ConnectionRequest request) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'requests', request.requestId, action],
      body: {'expectedVersion': request.version},
    );
  }

  static ConnectionRequest _request(Map<String, Object?> json) =>
      ConnectionRequest(
        requestId: Json.string(json, 'requestId'),
        senderId: Json.string(json, 'senderId'),
        senderName: Json.text(json, 'senderName'),
        recipientId: Json.string(json, 'recipientId'),
        recipientName: Json.text(json, 'recipientName'),
        status: Json.text(json, 'status'),
        createdAt: Json.date(json, 'createdAt') ?? DateTime.now(),
        version: Json.text(json, 'version'),
      );

  Future<List<Connection>> connections() async {
    final body = await _api.request(ApiMethod.get, [..._base, 'connections']);

    return Json.listOf(body, (json) {
      return Connection(
        connectionId: Json.string(json, 'connectionId'),
        travelerId: Json.string(json, 'travelerId'),
        fullName: Json.text(json, 'fullName'),
        connectedAt: Json.date(json, 'connectedAt') ?? DateTime.now(),
      );
    });
  }

  Future<void> disconnect(String connectionId) async {
    await _api.request(ApiMethod.post, [
      ..._base,
      'connections',
      connectionId,
      'disconnect',
    ]);
  }

  // ---- Safety ---------------------------------------------------------------

  Future<void> block(String travelerId) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'blocks'],
      body: {'travelerId': travelerId},
    );
  }

  Future<void> unblock(String travelerId) async {
    await _api.request(ApiMethod.delete, [..._base, 'blocks', travelerId]);
  }

  Future<List<BlockedTraveler>> blocks() async {
    final body = await _api.request(ApiMethod.get, [..._base, 'blocks']);

    return Json.listOf(body, (json) {
      return BlockedTraveler(
        travelerId: Json.string(json, 'travelerId'),
        fullName: Json.text(json, 'fullName'),
      );
    });
  }

  Future<void> report({
    required String travelerId,
    required String category,
    String? description,
  }) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'reports'],
      body: {
        'travelerId': travelerId,
        'category': category,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
  }

  // ---- Chat -----------------------------------------------------------------

  Future<List<ChatConversation>> inbox({bool archived = false}) async {
    final json = Json.map(
      await _api.request(
        ApiMethod.get,
        [..._base, 'chat', 'inbox'],
        query: {'Limit': '50', 'IsArchived': archived.toString()},
      ),
    );

    return Json.listOf(json['conversations'], (item) {
      return ChatConversation(
        connectionId: Json.string(item, 'connectionId'),
        travelerId: Json.string(item, 'travelerId'),
        fullName: Json.text(item, 'fullName'),
        lastMessage: Json.stringOrNull(item, 'lastMessage'),
        lastMessageAt: Json.date(item, 'lastMessageAt'),
        unreadCount: Json.integer(item, 'unreadCount'),
        isPinned: Json.boolean(item, 'isPinned'),
        isMuted: Json.boolean(item, 'isMuted'),
        isArchived: Json.boolean(item, 'isArchived'),
        markedUnread: Json.boolean(item, 'markedUnread'),
        isBlocked: Json.boolean(item, 'isBlocked'),
        version: Json.text(item, 'version'),
      );
    });
  }

  Future<List<ChatMessage>> messages(
    String connectionId, {
    int? afterSequence,
  }) async {
    final json = Json.map(
      await _api.request(
        ApiMethod.get,
        [..._base, 'chat', 'connections', connectionId, 'messages'],
        query: {'Limit': '50', 'AfterSequence': ?afterSequence?.toString()},
      ),
    );

    return Json.listOf(json['messages'], _message);
  }

  static ChatFile _file(Map<String, Object?> json) => ChatFile(
    id: Json.string(json, 'attachmentId'),
    name: Json.string(json, 'originalName'),
    mimeType: Json.string(json, 'mimeType'),
  );

  static const fileTypes = <String, String>{
    'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png',
    'webp': 'image/webp', 'pdf': 'application/pdf',
  };

  Future<ChatFile> uploadFile(String connectionId, String name, Uint8List data) async {
    final extension = name.split('.').last.toLowerCase();
    final mime = fileTypes[extension];
    final pdf = mime == 'application/pdf';
    if (mime == null || data.isEmpty || data.length > (pdf ? 10 : 5) * 1024 * 1024 ||
        !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(connectionId)) {
      throw const ApiFailure(ApiErrorKind.invalidRequest);
    }
    final leaf = name.split(RegExp(r'[/\\]')).last;
    final clean = leaf.replaceAll(RegExp(r'[^a-zA-Z0-9_. -]'), '_');
    final filename = clean.length > 180 || clean.startsWith('.') ? 'attachment.$extension' : clean;
    final boundary = 'SoloMate-${newUuid()}';
    final kind = pdf ? 'Pdf' : 'Image';
    final bytes = BytesBuilder(copy: false)
      ..add(utf8.encode('--$boundary\r\nContent-Disposition: form-data; name="ConnectionId"\r\n\r\n$connectionId\r\n'
        '--$boundary\r\nContent-Disposition: form-data; name="Kind"\r\n\r\n$kind\r\n'
        '--$boundary\r\nContent-Disposition: form-data; name="File"; filename="$filename"\r\n'
        'Content-Type: $mime\r\n\r\n'))
      ..add(data)
      ..add(utf8.encode('\r\n--$boundary--\r\n'));
    final response = await _api.chatAttachmentRequest(method: ApiMethod.post,
      multipartBytes: bytes.takeBytes(), boundary: boundary);
    return _file(Json.map(jsonDecode(response.body)));
  }

  Future<ChatMessage> sendFile(String connectionId, ChatFile file, String clientMessageId) async {
    return _message(Json.map(await _api.request(ApiMethod.post,
      [..._base, 'chat', 'messages'], body: {
        'connectionId': connectionId,
        'clientMessageId': clientMessageId,
        'kind': file.mimeType == 'application/pdf' ? 'Pdf' : 'Image',
        'attachmentIds': [file.id],
      })));
  }

  Future<Uint8List> downloadFile(ChatFile file) async {
    final response = await _api.chatAttachmentRequest(method: ApiMethod.get,
      attachmentId: file.id);
    final bytes = response.bodyBytes;
    final mime = response.contentType?.split(';').first.trim().toLowerCase();
    if (bytes == null || bytes.isEmpty || mime != file.mimeType ||
        !fileTypes.containsValue(mime)) {
      throw const ApiFailure(ApiErrorKind.invalidResponse);
    }
    return bytes;
  }

  Future<ChatMessage> sendText({
    required String connectionId,
    required String text,
    String? replyToMessageId,
  }) async {
    return _message(
      Json.map(
        await _api.request(
          ApiMethod.post,
          [..._base, 'chat', 'messages'],
          body: {
            'connectionId': connectionId,
            'clientMessageId': newUuid(),
            'kind': 'Text',
            'text': text,
            'attachmentIds': const <String>[],
            'replyToMessageId': ?replyToMessageId,
          },
        ),
      ),
    );
  }

  Future<ChatMessage> sendLocation({
    required String connectionId,
    required ChatLocation location,
  }) async {
    if (!location.isValid || (location.label?.length ?? 0) > 100) {
      throw ArgumentError('Invalid shared location.');
    }
    return _message(Json.map(await _api.request(
      ApiMethod.post,
      [..._base, 'chat', 'messages'],
      body: {
        'connectionId': connectionId,
        'clientMessageId': newUuid(),
        'kind': 'Location',
        'attachmentIds': const <String>[],
        'location': {
          'latitude': location.latitude,
          'longitude': location.longitude,
          if (location.label != null) 'label': location.label,
        },
      },
    )));
  }

  static ChatLocation? _location(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    final latitude = Json.number(raw, 'latitude');
    final longitude = Json.number(raw, 'longitude');
    if (latitude == null || longitude == null) return null;
    final location = ChatLocation(latitude: latitude, longitude: longitude,
      label: Json.stringOrNull(raw, 'label'));
    return location.isValid ? location : null;
  }

  Future<List<TripListItem>> shareableTrips() async {
    final trips = (await TripPlanningApiRepository(_api).trips())
        .where((trip) => SharedTrip.canShare(trip.status)).toList();
    trips.sort((a, b) => a.startDate.compareTo(b.startDate));
    return trips;
  }

  Future<ChatMessage> sendTripShare({required String connectionId,
    required String tripId, required String clientMessageId}) async {
    return _message(Json.map(await _api.request(
      ApiMethod.post, [..._base, 'chat', 'messages'],
      body: {'connectionId': connectionId, 'clientMessageId': clientMessageId,
        'kind': 'TripShare', 'tripId': tripId, 'attachmentIds': const <String>[]},
    )));
  }

  Future<String> saveSharedTrip(String connectionId, int sequence, String startDate) async {
    final json = Json.map(await _api.request(ApiMethod.post,
        [..._base, 'chat', 'connections', connectionId, 'shared-trip', '$sequence', 'save'],
        body: {'startDate': startDate}));
    return Json.string(json, 'tripId');
  }

  Future<Map<String, SharedTripPlaceDetails>> sharedTripPlaceDetails(
      String connectionId, int sequence) async {
    final json = Json.map(await _api.request(ApiMethod.get,
        [..._base, 'chat', 'connections', connectionId, 'shared-trip', '$sequence']));
    return {for (final item in Json.listOf(json['places'], Json.map))
      Json.string(item, 'attractionId'): SharedTripPlaceDetails(
        name: Json.text(item, 'name'), placeId: Json.text(item, 'placeId'),
        attributions: Json.listOf(item['attributions'], Json.map))};
  }

  static SharedTrip? _tripShare(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    return SharedTrip(tripId: Json.string(raw, 'tripId'),
      title: Json.text(raw, 'title'), districtName: Json.text(raw, 'districtName'),
      startDate: Json.text(raw, 'startDate'), endDate: Json.text(raw, 'endDate'),
      placeCount: Json.integer(raw, 'placeCount'),
      days: Json.listOf(raw['days'], (day) => SharedTripDay(
        dayNumber: Json.integer(day, 'dayNumber'), date: Json.text(day, 'date'),
        places: Json.listOf(day['places'], (place) => SharedTripPlace(
          attractionId: Json.string(place, 'attractionId'), name: Json.text(place, 'name'),
          visitMinutes: Json.integer(place, 'visitMinutes'),
          plannedArrivalUtc: Json.date(place, 'plannedArrivalUtc'))))));
  }

  Future<ChatMessage> sendContact({
    required String connectionId,
    required ChatContact contact,
  }) async {
    if (!contact.isValid) throw ArgumentError('Invalid contact details.');
    return _message(Json.map(await _api.request(
      ApiMethod.post,
      [..._base, 'chat', 'messages'],
      body: {
        'connectionId': connectionId,
        'clientMessageId': newUuid(),
        'kind': 'Contact',
        'attachmentIds': const <String>[],
        'contact': {
          'displayName': contact.displayName.trim(),
          'phoneNumber': contact.phoneNumber.trim(),
        },
      },
    )));
  }

  static ChatContact? _contact(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    final contact = ChatContact(
      displayName: Json.text(raw, 'displayName'),
      phoneNumber: Json.text(raw, 'phoneNumber'),
    );
    return contact.isValid ? contact : null;
  }

  Future<ChatMessage> edit(ChatMessage message, String content) async {
    return _message(
      Json.map(
        await _api.request(
          ApiMethod.put,
          [..._base, 'chat', 'messages', message.messageId],
          body: {'content': content, 'expectedVersion': message.version},
        ),
      ),
    );
  }

  Future<void> deleteForMe(String messageId) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'chat', 'messages', messageId, 'delete-for-me'],
      body: {'operationId': newUuid()},
    );
  }

  Future<void> forward(String messageId, String targetConnectionId) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'chat', 'messages', messageId, 'forward'],
      body: {
        'targetConnectionId': targetConnectionId,
        'clientMessageId': newUuid(),
      },
    );
  }

  Future<void> markRead(String connectionId, int throughSequence) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'chat', 'receipts', 'read'],
      body: {'connectionId': connectionId, 'throughSequence': throughSequence},
    );
  }

  Future<void> markDelivered(String messageId) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'chat', 'receipts', 'delivered'],
      body: {'messageId': messageId},
    );
  }

  Future<void> setPreferences(
    ChatConversation chat, {
    bool? pinned,
    bool? muted,
    bool? archived,
    bool? markedUnread,
  }) async {
    await _api.request(
      ApiMethod.patch,
      [..._base, 'chat', 'connections', chat.connectionId, 'preferences'],
      body: {
        'isPinned': ?pinned,
        'isMuted': ?muted,
        'isArchived': ?archived,
        'markedUnread': ?markedUnread,
        // A chat nobody has set preferences on has no version yet; the
        // server then expects the field to be left out.
        if (chat.version.isNotEmpty) 'expectedVersion': chat.version,
      },
    );
  }

  Future<void> clearChat(ChatConversation chat) => _chatMutation('clear', chat);

  Future<void> deleteChat(ChatConversation chat) =>
      _chatMutation('delete', chat);

  Future<void> _chatMutation(String action, ChatConversation chat) async {
    await _api.request(
      ApiMethod.post,
      [..._base, 'chat', 'connections', chat.connectionId, action],
      body: {
        'operationId': newUuid(),
        if (chat.version.isNotEmpty) 'expectedVersion': chat.version,
      },
    );
  }

  static ChatMessage _message(Map<String, Object?> json) => ChatMessage(
    messageId: Json.string(json, 'messageId'),
    connectionId: Json.string(json, 'connectionId'),
    senderId: Json.string(json, 'senderId'),
    sequence: Json.integer(json, 'sequence'),
    kind: Json.text(json, 'kind'),
    sharedTrip: Json.text(json, 'kind') == 'TripShare' && !Json.boolean(json, 'isDeleted')
        ? _tripShare(json['tripShare']) : null,
    contact: Json.text(json, 'kind') == 'Contact'
        ? _contact(json['contact']) : null,
    location: Json.text(json, 'kind') == 'Location'
        ? _location(json['location']) : null,
    text: Json.stringOrNull(json, 'text'),
    replyToMessageId: Json.stringOrNull(json, 'replyToMessageId'),
    sentAt: Json.date(json, 'sentAt') ?? DateTime.now(),
    deliveredAt: Json.date(json, 'deliveredAt'),
    readAt: Json.date(json, 'readAt'),
    editedAt: Json.date(json, 'editedAt'),
    files: json['attachments'] == null ? const [] : Json.listOf(json['attachments'], _file),
    isDeleted: Json.boolean(json, 'isDeleted'),
    isForwarded: Json.boolean(json, 'isForwarded'),
    version: Json.text(json, 'version'),
  );
}
