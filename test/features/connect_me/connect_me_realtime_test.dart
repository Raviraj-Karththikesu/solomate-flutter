import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/realtime/realtime_connection.dart';
import 'package:solomate_flutter/core/realtime/signalr_realtime_connection.dart';
import 'package:solomate_flutter/features/connect_me/infrastructure/connect_me_realtime.dart';

final class _FakeHub implements HubRealtimeConnection {
  final events$ = StreamController<RealtimeEvent>.broadcast();
  final reconnected$ = StreamController<void>.broadcast();
  final calls = <String>[];
  bool failJoin = false;
  RealtimeConnectionState _state = RealtimeConnectionState.disconnected;

  @override
  RealtimeConnectionState get state => _state;

  @override
  Stream<RealtimeConnectionState> get stateChanges => const Stream.empty();

  @override
  Stream<RealtimeEvent> get events => events$.stream;

  @override
  Stream<void> get reconnected => reconnected$.stream;

  @override
  Future<void> connect() async => _state = RealtimeConnectionState.connected;

  @override
  Future<void> disconnect() async =>
      _state = RealtimeConnectionState.disconnected;

  @override
  Future<void> dispose() async {}

  @override
  Future<Object?> invoke(
    String method, [
    List<Object> arguments = const [],
  ]) async {
    calls.add('$method:${arguments.join(',')}');
    if (failJoin && method == 'JoinConversation') {
      throw const ApiFailure(ApiErrorKind.forbidden);
    }

    return null;
  }
}

void main() {
  test('joins the conversation and refreshes on the hub event only', () async {
    final hub = _FakeHub();
    final live = ConnectMeRealtime(hub);
    var refreshes = 0;

    expect(await live.start('c1', onRefresh: () => refreshes++), isTrue);
    expect(hub.calls, ['JoinConversation:c1']);
    expect(live.isLive, isTrue);

    hub.events$.add(const RealtimeEvent('SomethingElse'));
    hub.events$.add(const RealtimeEvent('ConnectMeRefreshRequired'));
    await Future<void>.delayed(Duration.zero);

    expect(refreshes, 1);
  });

  test('rejoins and catches up after an automatic reconnect', () async {
    final hub = _FakeHub();
    final live = ConnectMeRealtime(hub);
    var refreshes = 0;
    await live.start('c1', onRefresh: () => refreshes++);

    hub.reconnected$.add(null);
    await Future<void>.delayed(Duration.zero);

    expect(hub.calls, ['JoinConversation:c1', 'JoinConversation:c1']);
    expect(refreshes, 1);
  });

  test('a refused join is not treated as live', () async {
    final hub = _FakeHub()..failJoin = true;
    final live = ConnectMeRealtime(hub);

    expect(await live.start('c1', onRefresh: () {}), isFalse);
    expect(live.isLive, isFalse);
  });

  test('stop leaves the conversation and ignores later events', () async {
    final hub = _FakeHub();
    final live = ConnectMeRealtime(hub);
    var refreshes = 0;
    await live.start('c1', onRefresh: () => refreshes++);

    await live.stop();
    hub.events$.add(const RealtimeEvent('ConnectMeRefreshRequired'));
    await Future<void>.delayed(Duration.zero);

    expect(hub.calls.last, 'LeaveConversation:c1');
    expect(refreshes, 0);
    expect(live.isLive, isFalse);
  });

  test('without a hub adapter it reports realtime unavailable', () async {
    final live = ConnectMeRealtime(const DisabledRealtimeConnection());

    expect(await live.start('c1', onRefresh: () {}), isFalse);
  });

  test('the SignalR adapter refuses to connect without a session', () async {
    final session = SessionStore();
    final connection = SignalRRealtimeConnection(
      hubUri: Uri.parse('https://localhost:7120/hubs/chat'),
      session: session,
    );

    await expectLater(
      connection.connect(),
      throwsA(
        isA<ApiFailure>().having(
          (f) => f.kind,
          'kind',
          ApiErrorKind.unauthorized,
        ),
      ),
    );
    expect(connection.state, RealtimeConnectionState.disconnected);

    await connection.dispose();
    session.dispose();
  });
}
