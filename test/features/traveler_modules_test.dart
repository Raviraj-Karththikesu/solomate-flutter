import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';
import 'package:solomate_flutter/features/help_me/domain/help_location.dart';
import 'package:solomate_flutter/features/help_me/domain/help_models.dart';
import 'package:solomate_flutter/features/help_me/infrastructure/help_me_api_repository.dart';
import 'package:solomate_flutter/features/permissions_notifications/infrastructure/notifications_api_repository.dart';
import 'package:solomate_flutter/features/trip_planning/domain/trip_models.dart';
import 'package:solomate_flutter/features/trip_planning/infrastructure/trip_planning_api_repository.dart';
import 'package:solomate_flutter/features/trip_planning/presentation/route_map_preview.dart';
import 'package:solomate_flutter/shared/api/json_reader.dart';
import 'package:solomate_flutter/shared/api/uuid.dart';

/// Replies with scripted bodies and records every request.
final class _Scripted implements ApiTransport {
  final requests = <ApiRequest>[];
  final replies = <ApiResponse>[];

  void reply(int status, Object? body) => replies.add(
    ApiResponse(statusCode: status, body: body == null ? '' : jsonEncode(body)),
  );

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);
    return replies.removeAt(0);
  }
}

({_Scripted transport, ApiClient api}) _setup() {
  final transport = _Scripted();

  return (
    transport: transport,
    api: ApiClient(
      config: ApiConfig('https://localhost:7120'),
      transport: transport,
    ),
  );
}

const _uuid = '11111111-1111-4111-8111-111111111111';

void main() {
  group('Json reader', () {
    test('wrong shapes become invalidResponse, never a cast error', () {
      expect(
        () => Json.map('nope'),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.kind,
            'kind',
            ApiErrorKind.invalidResponse,
          ),
        ),
      );
      expect(Json.integer(const {'n': 'x'}, 'n', fallback: 7), 7);
      expect(Json.strings(const {'a': 1}, 'a'), isEmpty);
    });

    test('newUuid is a v4 uuid and unique', () {
      final a = newUuid();
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(a),
        isTrue,
      );
      expect(newUuid(), isNot(a));
    });

    test('ApiFailure carries the server problem code', () async {
      final s = _setup();
      s.transport.reply(409, {'code': 'ACTIVE_REQUEST_EXISTS'});

      await expectLater(
        HelpMeApiRepository(s.api).myRequests(),
        throwsA(
          isA<ApiFailure>()
              .having((e) => e.kind, 'kind', ApiErrorKind.conflict)
              .having((e) => e.code, 'code', 'ACTIVE_REQUEST_EXISTS'),
        ),
      );
    });
  });

  group('Trip Planning', () {
    test('lists districts and interests from the catalogue', () async {
      final s = _setup();
      s.transport.reply(200, [
        {'id': _uuid, 'name': 'Kandy'},
      ]);

      final result = await TripPlanningApiRepository(s.api).districts();

      expect(result.single.name, 'Kandy');
      expect(s.transport.requests.single.uri.path, '/api/v1/districts');
    });

    test('attraction search sends the required filters', () async {
      final s = _setup();
      s.transport.reply(200, {
        'items': [
          {
            'attractionId': _uuid,
            'districtId': _uuid,
            'name': 'Kandy Lake',
            'description': 'A lake.',
            'distanceKm': 95.7,
            'defaultVisitMinutes': 60,
            'interestIds': [_uuid],
          },
        ],
      });

      final items = await TripPlanningApiRepository(s.api).searchAttractions(
        districtId: _uuid,
        origin: TripAnchor.all.first,
        radiusKm: 500,
      );

      final query = s.transport.requests.single.uri.queryParameters;
      expect(items.single.name, 'Kandy Lake');
      expect(query['DistrictId'], _uuid);
      expect(query['RadiusKm'], '500.0');
      expect(query['StartLat'], isNotNull);
    });

    test('route estimate posts manual locations and parses the days', () async {
      final s = _setup();
      s.transport.reply(200, {
        'routeStatus': 'Available',
        'distanceMeters': 160000,
        'durationSeconds': 9000,
        'encodedPolyline': '_p~iF~ps|U_ulLnnqC_mqNvxq`@',
        'legResults': [
          {'legNumber': 1, 'status': 'Available', 'distanceMeters': 5000},
        ],
        'proposedDays': [
          {
            'dayNumber': 1,
            'localDate': '2026-12-05',
            'stops': [
              {
                'attractionId': _uuid,
                'attractionName': 'Kandy Lake',
                'sortOrder': 1,
                'visitMinutes': 60,
                'plannedArrivalUtc': '2026-12-05T04:00:00Z',
                'plannedDepartureUtc': '2026-12-05T05:00:00Z',
              },
            ],
          },
        ],
      });

      final estimate = await TripPlanningApiRepository(s.api).estimate(
        districtId: _uuid,
        start: TripAnchor.all.first,
        destination: TripAnchor.all[1],
        startDate: DateTime(2026, 12, 5),
        endDate: DateTime(2026, 12, 5),
        stops: [
          DraftStop(
            const Attraction(
              attractionId: _uuid,
              districtId: _uuid,
              name: 'Kandy Lake',
            ),
          ),
        ],
      );

      final body =
          jsonDecode(s.transport.requests.single.body!) as Map<String, Object?>;
      expect(body['travelMode'], 'DRIVE');
      expect((body['origin'] as Map)['source'], 'manual');
      expect(body['startDate'], '2026-12-05');
      expect(estimate.isAvailable, isTrue);
      expect(estimate.days.single.stops.single.attractionName, 'Kandy Lake');
      expect(formatDistance(estimate.distanceMeters), '160.0 km');
      expect(formatDuration(estimate.durationSeconds), '2 h 30 min');
    });

    test('an unavailable route is an error, never a saved trip', () async {
      final s = _setup();
      s.transport.reply(503, {'routeStatus': 'Unavailable'});

      await expectLater(
        TripPlanningApiRepository(s.api).estimate(
          districtId: _uuid,
          start: TripAnchor.all.first,
          destination: TripAnchor.all.first,
          startDate: DateTime(2026, 12, 5),
          endDate: DateTime(2026, 12, 5),
          stops: const [],
        ),
        throwsA(isA<ApiFailure>()),
      );
    });

    test('decodes a Google encoded polyline', () {
      final points = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');

      expect(points.length, 3);
      expect(points.first.$1, closeTo(38.5, 1e-6));
      expect(points.first.$2, closeTo(-120.2, 1e-6));
    });

    test('nearest anchor maps saved coordinates back to a start point', () {
      expect(TripAnchor.nearest(7.29, 80.63).name, 'Kandy city');
    });
  });

  group('Connect Me', () {
    test('parses discovery, requests and the inbox', () async {
      final s = _setup();
      final repository = ConnectMeApiRepository(s.api);

      s.transport.reply(200, {
        'travelers': [
          {
            'userId': _uuid,
            'fullName': 'Nimali Silva',
            'country': 'LK',
            'interests': ['History'],
            'matchPercentage': 50,
            'emailVerified': true,
            'connectionStatus': 'None',
          },
        ],
        'hasMore': false,
      });
      final page = await repository.travelers(search: 'nim');
      expect(page.travelers.single.matchPercentage, 50);
      expect(
        s.transport.requests.last.uri.queryParameters['SearchTerm'],
        'nim',
      );

      s.transport.reply(200, [
        {
          'requestId': _uuid,
          'senderId': _uuid,
          'senderName': 'Kasun',
          'recipientId': _uuid,
          'recipientName': 'Aisha',
          'status': 'Pending',
          'createdAt': '2026-12-01T10:24:13Z',
          'version': 'AAAAAAABY5E=',
        },
      ]);
      final requests = await repository.requests();
      expect(requests.single.isPending, isTrue);

      s.transport.reply(200, {
        'conversations': [
          {
            'connectionId': _uuid,
            'travelerId': _uuid,
            'fullName': 'Kasun',
            'lastMessage': 'Hi',
            'unreadCount': 2,
            'isPinned': true,
            'isMuted': false,
            'isArchived': false,
            'markedUnread': false,
            'isBlocked': false,
            'version': 'AAAAAAABY5E=',
          },
        ],
        'hasMore': false,
      });
      final inbox = await repository.inbox();
      expect(inbox.single.unreadCount, 2);
      expect(inbox.single.isPinned, isTrue);
    });

    test('message history asks for a valid page size', () async {
      final s = _setup();
      s.transport.reply(200, {'messages': []});

      await ConnectMeApiRepository(s.api).messages(_uuid);

      expect(s.transport.requests.single.uri.queryParameters['Limit'], '50');
    });

    test('sending text uses an idempotency client id', () async {
      final s = _setup();
      s.transport.reply(200, {
        'messageId': _uuid,
        'connectionId': _uuid,
        'senderId': _uuid,
        'sequence': 1,
        'kind': 'Text',
        'text': 'Hello',
        'sentAt': '2026-12-01T10:30:00Z',
        'isDeleted': false,
        'isForwarded': false,
        'version': 'AAAAAAABY5E=',
      });

      final message = await ConnectMeApiRepository(s.api)
          .sendText(connectionId: _uuid, text: 'Hello');

      final body =
          jsonDecode(s.transport.requests.single.body!) as Map<String, Object?>;
      expect(body['kind'], 'Text');
      expect(body['clientMessageId'], isA<String>());
      expect(message.preview, 'Hello');
    });
  });

  group('HelpMe', () {
    test('creating a request sends consent and an idempotency key', () async {
      final s = _setup();
      s.transport.reply(201, {
        'requestId': _uuid,
        'categoryCode': 'DIRECTIONS',
        'urgency': 'NORMAL',
        'details': 'Need directions please.',
        'status': 1,
        'createdAt': '2026-12-01T10:13:13Z',
        'location': {'accessLevel': 1, 'locationLabel': 'Colombo Fort'},
        'assignment': null,
        'version': 'AAAAAAABY2I=',
      });

      final request = await HelpMeApiRepository(s.api).create(
        categoryCode: 'DIRECTIONS',
        urgency: 'NORMAL',
        details: 'Need directions please.',
        location: HelpLocation.chosen(TripAnchor.all.first),
        shareLocation: true,
      );

      final body =
          jsonDecode(s.transport.requests.single.body!) as Map<String, Object?>;
      expect(body['locationSharingConsent'], isTrue);
      expect(body['idempotencyKey'], isA<String>());
      expect(request.isActive, isTrue);
      expect(HelpStatus.label(request.status), 'Looking for helpers');
    });

    test('parses offers and the helper assignment', () async {
      final s = _setup();
      final repository = HelpMeApiRepository(s.api);

      s.transport.reply(200, [
        {
          'offerId': _uuid,
          'requestId': _uuid,
          'categoryCode': 'DIRECTIONS',
          'urgency': 'NORMAL',
          'approximateLocationLabel': 'Colombo Fort',
          'status': 1,
          'sentAt': '2026-12-01T10:14:52Z',
          'expiresAt': '2099-12-01T10:19:52Z',
          'version': 'v1',
        },
      ]);
      final offers = await repository.offers();
      expect(offers.single.isPending, isTrue);

      s.transport.reply(200, [
        {
          'assignmentId': _uuid,
          'requestId': _uuid,
          'helperUserId': _uuid,
          'helperDisplayName': 'Helper',
          'status': 1,
          'assignedAt': '2026-12-01T10:14:56Z',
          'version': 'v2',
        },
      ]);
      final assignments = await repository.myAssignments();
      expect(assignments.single.canMarkOnTheWay, isTrue);
      expect(s.transport.requests.last.uri.path, '/api/v1/assignments/mine');
    });

    test('progress updates send the version the helper last saw', () async {
      final s = _setup();
      s.transport.reply(200, {
        'assignmentId': _uuid,
        'requestId': _uuid,
        'helperUserId': _uuid,
        'helperDisplayName': 'Helper',
        'status': 2,
        'version': 'v3',
      });

      final updated = await HelpMeApiRepository(s.api).markProgress(
        const HelpAssignment(
          assignmentId: _uuid,
          requestId: _uuid,
          helperName: 'Helper',
          status: 1,
          version: 'v2',
        ),
        'ON_THE_WAY',
      );

      final body =
          jsonDecode(s.transport.requests.single.body!) as Map<String, Object?>;
      expect(body['status'], 'ON_THE_WAY');
      expect(body['expectedVersion'], 'v2');
      expect(updated.canMarkArrived, isTrue);
    });
  });

  group('Notifications', () {
    test('inbox, target and preferences', () async {
      final s = _setup();
      final repository = NotificationsApiRepository(s.api);

      s.transport.reply(200, {
        'items': [
          {
            'id': _uuid,
            'category': 'connect.request',
            'summary': 'You have a new connection request.',
            'createdAt': '2026-12-01T10:24:14Z',
            'readAt': null,
          },
        ],
        'nextCursor': null,
        'readAllBoundary': 'b1',
        'unreadCount': 1,
      });
      final page = await repository.inbox(unreadOnly: true);
      expect(page.items.single.isUnread, isTrue);
      expect(page.unreadCount, 1);
      expect(
        s.transport.requests.single.uri.queryParameters['filter'],
        'unread',
      );

      s.transport.reply(200, {
        'targetType': 'ConnectionRequest',
        'targetId': _uuid,
        'available': true,
      });
      expect((await repository.target(_uuid)).available, isTrue);

      s.transport.reply(200, {
        'pushEnabled': true,
        'connectMePush': true,
        'chatPush': false,
        'helpMePush': true,
        'version': 3,
      });
      final prefs = await repository.preferences();
      expect(prefs.copyWith(chatPush: true).chatPush, isTrue);
      expect(prefs.version, 3);
    });
  });
}
