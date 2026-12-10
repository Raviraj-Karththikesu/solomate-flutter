import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/help_me/domain/help_models.dart';
import 'package:solomate_flutter/features/help_me/infrastructure/help_me_api_repository.dart';
import 'package:solomate_flutter/features/help_me/presentation/views/help_me_request_flow.dart';
import 'package:solomate_flutter/features/help_me/presentation/widgets/help_tracking.dart';

/// Answers like the backend: the request (with its current status) and the
/// helper's tracking; records every call.
final class _Server implements ApiTransport {
  _Server(this.status);

  int status;
  Map<String, Object?> tracking = {'active': false, 'status': 'Assigned'};
  final calls = <String>[];
  final bodies = <String, Map<String, Object?>>{};

  Map<String, Object?> get _request => {
    'requestId': 'r1',
    'categoryCode': 'DIRECTIONS',
    'urgency': 'URGENT',
    'details': 'Need directions to the station.',
    'status': status,
    'createdAt': '2026-12-03T08:00:00Z',
    'version': 'v$status',
    'location': {'locationLabel': 'Kandy town'},
    if (status >= HelpStatus.accepted)
      'assignment': {
        'assignmentId': 'a1',
        'requestId': 'r1',
        'helperDisplayName': 'Nimali Silva',
        'status': 2,
        'version': 'av',
      },
  };

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    final path = request.uri.path;
    calls.add('${request.method.name.toUpperCase()} $path');
    if (request.body != null) {
      bodies[path] = jsonDecode(request.body!) as Map<String, Object?>;
    }
    if (path.endsWith('/tracking')) {
      return ApiResponse(statusCode: 200, body: jsonEncode(tracking));
    }
    if (path.endsWith('/cancel')) status = HelpStatus.cancelled;
    if (path.endsWith('/complete')) status = HelpStatus.completed;
    if (path.endsWith('/feedback')) {
      return const ApiResponse(statusCode: 201, body: '{}');
    }

    return ApiResponse(statusCode: 200, body: jsonEncode(_request));
  }
}

HelpRequest _initial(int status) => HelpRequest(
  requestId: 'r1',
  categoryCode: 'DIRECTIONS',
  urgency: 'URGENT',
  details: 'Need directions to the station.',
  status: status,
  createdAt: DateTime.utc(2026, 12, 3, 8),
  version: 'v$status',
  locationLabel: 'Kandy town',
  assignment: status >= HelpStatus.accepted
      ? const HelpAssignment(
          assignmentId: 'a1',
          requestId: 'r1',
          helperName: 'Nimali Silva',
          status: 2,
          version: 'av',
        )
      : null,
);

Future<void> _show(WidgetTester tester, _Server server) async {
  // Wide enough for the square test font on her buttons.
  tester.view.physicalSize = const Size(1500, 2700);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: HelpMeRequestFlow(
        repository: HelpMeApiRepository(
          ApiClient(
            config: ApiConfig('https://localhost:7120'),
            transport: server,
          ),
        ),
        initial: _initial(server.status),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

/// The searching radar never stops animating, so pump a fixed time instead of settling.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  testWidgets('while searching, the Searching screen is shown', (tester) async {
    await _show(tester, _Server(HelpStatus.searching));

    expect(find.byKey(const Key('flow_searching')), findsOneWidget);
    await _end(tester);
  });

  testWidgets(
    'on the way: Helper Matched shows the helper, the live map, distance and pickup',
    (tester) async {
      final server = _Server(HelpStatus.onTheWay)
        ..tracking = {
          'active': true,
          'status': 'OnTheWay',
          'latitude': 7.2906,
          'longitude': 80.6337,
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
          'isStale': false,
          'remainingMeters': 1200,
          'remainingSeconds': 300,
        };

      await _show(tester, server);

      expect(find.byKey(const Key('flow_matched')), findsOneWidget);
      expect(find.text('Nimali Silva'), findsOneWidget);
      expect(find.byKey(const Key('flow_live_map')), findsOneWidget);
      expect(find.byType(HelperLiveMap), findsOneWidget);
      expect(find.text('Distance: 1.2 km'), findsOneWidget);
      expect(find.text('5 min'), findsOneWidget);
      expect(find.text('Kandy town'), findsOneWidget);
      expect(server.calls, contains('GET /api/v1/assignments/a1/tracking'));
      await _end(tester);
    },
  );

  testWidgets('assigned but not yet moving: no map, an honest note', (
    tester,
  ) async {
    await _show(tester, _Server(HelpStatus.accepted));

    expect(find.byKey(const Key('flow_matched')), findsOneWidget);
    expect(find.byKey(const Key('flow_tracking_note')), findsOneWidget);
    expect(find.byType(HelperLiveMap), findsNothing);
    await _end(tester);
  });

  testWidgets('cancel uses the sheet reason and shows the Cancelled screen', (
    tester,
  ) async {
    final server = _Server(HelpStatus.searching);
    await _show(tester, server);

    await tester.tap(find.text('Cancel Request').first);
    await _settle(tester);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await _settle(tester);
    await tester.tap(find.text('I no longer need help').last);
    await _settle(tester);
    // The sheet's own confirm button is also labelled "Cancel Request".
    final confirm = find.text('Cancel Request').last;
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(server.calls, contains('POST /api/v1/help-requests/r1/cancel'));
    expect(
      server.bodies['/api/v1/help-requests/r1/cancel']?['reason'],
      'I no longer need help',
    );
    expect(find.byKey(const Key('flow_cancelled')), findsOneWidget);
    await _end(tester);
  });

  testWidgets('arrived: completing calls the API and shows Completed', (
    tester,
  ) async {
    final server = _Server(HelpStatus.arrived);
    await _show(tester, server);

    expect(find.byKey(const Key('flow_arrived')), findsOneWidget);
    final complete = find.textContaining('Complete').last;
    await tester.ensureVisible(complete);
    await tester.tap(complete);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(server.calls, contains('POST /api/v1/help-requests/r1/complete'));
    expect(find.byKey(const Key('flow_completed')), findsOneWidget);
    await _end(tester);
  });
}
