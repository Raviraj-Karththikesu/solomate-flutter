import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';
import 'package:solomate_flutter/features/connect_me/presentation/views/shared_trip_screen.dart';

final class _Server implements ApiTransport {
  Map<String, Object?>? body;

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    body = jsonDecode(request.body!) as Map<String, Object?>;

    return ApiResponse(
      statusCode: 200,
      body: jsonEncode({
        'messageId': 'm1',
        'connectionId': body!['connectionId'],
        'senderId': 'me',
        'clientMessageId': body!['clientMessageId'],
        'sequence': 5,
        'kind': 'TripShare',
        'text': null,
        'attachments': <Object>[],
        'tripShare': {
          'tripId': body!['tripId'],
          'title': 'Kandy culture weekend',
          'districtName': 'Colombo',
          'startDate': '2026-12-20',
          'endDate': '2026-12-21',
          'placeCount': 2,
          'days': [
            {
              'dayNumber': 1,
              'date': '2026-12-20',
              'places': [
                {
                  'attractionId': 'a1',
                  'name': 'Gangaramaya Temple',
                  'visitMinutes': 60,
                  'plannedArrivalUtc': '2026-12-20T02:38:00Z',
                },
                {
                  'attractionId': 'a2',
                  'name': 'Colombo National Museum',
                  'visitMinutes': 120,
                  'plannedArrivalUtc': null,
                },
              ],
            },
          ],
        },
        'sentAt': '2026-12-02T10:00:00Z',
        'isDeleted': false,
        'isForwarded': false,
        'version': 'AAAAAAAAAAE=',
      }),
    );
  }
}

void main() {
  test(
    'sharing a trip sends only its id and parses the server snapshot',
    () async {
      final server = _Server();
      final repo = ConnectMeApiRepository(
        ApiClient(
          config: ApiConfig('https://localhost:7120'),
          transport: server,
        ),
      );

      final message = await repo.sendTripShare(
        connectionId: 'c1',
        tripId: 't1',
        clientMessageId: 'fixed',
      );

      expect(server.body!['kind'], 'TripShare');
      expect(server.body!['tripId'], 't1');
      expect(server.body!['clientMessageId'], 'fixed');
      // The client never sends the itinerary itself: the server builds it.
      expect(server.body!.containsKey('tripShare'), isFalse);

      final trip = message.tripShare!;
      expect(trip.title, 'Kandy culture weekend');
      expect(trip.placeCount, 2);
      expect(trip.dates, '2026-12-20 to 2026-12-21');
      expect(trip.days.single.places.map((p) => p.name), [
        'Gangaramaya Temple',
        'Colombo National Museum',
      ]);
    },
  );

  testWidgets('View Plan shows the itinerary read-only', (tester) async {
    final server = _Server();
    final repo = ConnectMeApiRepository(
      ApiClient(config: ApiConfig('https://localhost:7120'), transport: server),
    );
    final message = await repo.sendTripShare(connectionId: 'c1', tripId: 't1');

    await tester.pumpWidget(
      MaterialApp(
        home: SharedTripScreen(trip: message.tripShare!, sharedBy: 'Liam'),
      ),
    );

    expect(find.text('Kandy culture weekend'), findsOneWidget);
    expect(find.text('Gangaramaya Temple'), findsOneWidget);
    expect(find.text('Colombo National Museum'), findsOneWidget);
    expect(find.textContaining('read-only copy'), findsOneWidget);
    // Nothing to edit, save or delete.
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });
}
