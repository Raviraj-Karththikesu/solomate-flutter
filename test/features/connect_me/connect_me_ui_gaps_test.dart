import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_api_repository.dart';
import 'package:solomate_flutter/features/connect_me/presentation/connect_me_tab.dart';
import 'package:solomate_flutter/features/connect_me/presentation/traveler_profile_screen.dart';

final class _Transport implements ApiTransport {
  _Transport(this.respond);

  final String Function(ApiRequest request) respond;

  @override
  Future<ApiResponse> send(ApiRequest request) async =>
      ApiResponse(statusCode: 200, body: respond(request));
}

ConnectMeApiRepository _repo(String Function(ApiRequest) respond) =>
    ConnectMeApiRepository(
      ApiClient(
        config: ApiConfig('https://localhost:7120'),
        transport: _Transport(respond),
      ),
    );

String _profile(String status) =>
    '{"userId":"u2","fullName":"Nimali Silva","country":"LK","bio":"Guide",'
    '"interests":["Beaches"],"matchPercentage":0,"emailVerified":true,'
    '"connectionStatus":"$status"}';

const _received =
    '[{"requestId":"r1","senderId":"u2","senderName":"Liam Walker",'
    '"recipientId":"me","recipientName":"Me","status":"Pending",'
    '"createdAt":"2026-12-02T03:00:00Z","version":"AAAAAAAAAAE="}]';

void main() {
  testWidgets('a received request has clearly labelled Accept and Decline', (
    tester,
  ) async {
    final repo = _repo(
      (r) => r.uri.path.endsWith('/requests') ? _received : '[]',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectMeTab(repository: repo, myUserId: 'me'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Requests').first);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('Liam Walker'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Decline'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Accept'), findsOneWidget);
    expect(find.byKey(const Key('accept_r1')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a pending profile updates itself once the request is answered', (
    tester,
  ) async {
    var status = 'Pending';
    final repo = _repo((r) => _profile(status));

    await tester.pumpWidget(
      MaterialApp(
        home: TravelerProfileScreen(
          travelerId: 'u2',
          repository: repo,
          myUserId: 'me',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Request pending'), findsOneWidget);
    expect(find.text('Open chat'), findsNothing);

    // The other traveler accepts; no tap or reload on this screen.
    status = 'Active';
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Open chat'), findsOneWidget);
    expect(find.text('Request pending'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a profile that is not pending is not polled', (tester) async {
    var calls = 0;
    final repo = _repo((r) {
      calls++;
      return _profile('None');
    });

    await tester.pumpWidget(
      MaterialApp(
        home: TravelerProfileScreen(
          travelerId: 'u2',
          repository: repo,
          myUserId: 'me',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final first = calls;
    await tester.pump(const Duration(seconds: 20));

    expect(calls, first);

    await tester.pumpWidget(const SizedBox());
  });
}
