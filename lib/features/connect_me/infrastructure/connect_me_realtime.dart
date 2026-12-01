import 'dart:async';

import '../../../core/realtime/realtime_connection.dart';
import '../../../core/realtime/signalr_realtime_connection.dart';

/// Connect Me's use of the shared chat hub (`/hubs/chat`).
///
/// The hub contract (verified against the backend): a signed-in traveler
/// connects, calls `JoinConversation(connectionId)` (the server checks the
/// connection, both accounts, restrictions and blocks), and is then sent the
/// content-free event `ConnectMeRefreshRequired` whenever that conversation
/// changes. The messages themselves are always read over REST, so nothing
/// private travels in the event and the server stays the source of truth.
///
/// If the hub is unavailable the caller keeps polling; this class never
/// pretends a connection exists.
final class ConnectMeRealtime {
  ConnectMeRealtime(this._connection);

  final RealtimeConnection _connection;

  StreamSubscription<RealtimeEvent>? _eventSub;
  StreamSubscription<void>? _reconnectSub;
  String? _joined;

  HubRealtimeConnection? get _hub {
    final connection = _connection;

    return connection is HubRealtimeConnection ? connection : null;
  }

  /// True while the hub is connected and this conversation is joined.
  bool get isLive =>
      _joined != null && _connection.state == RealtimeConnectionState.connected;

  /// Connects (if needed), joins [connectionId] and calls [onRefresh] each time
  /// the server says the conversation changed, and once after every automatic
  /// reconnect. Returns false when realtime is not available.
  Future<bool> start(
    String connectionId, {
    required void Function() onRefresh,
  }) async {
    final hub = _hub;
    if (hub == null) return false;

    try {
      await hub.connect();
      await hub.invoke('JoinConversation', [connectionId]);
    } on Object {
      return false;
    }

    _joined = connectionId;

    await _eventSub?.cancel();
    _eventSub = hub.events
        .where((event) => event.name == 'ConnectMeRefreshRequired')
        .listen((_) => onRefresh());

    await _reconnectSub?.cancel();
    _reconnectSub = hub.reconnected.listen((_) async {
      // A reconnect is a new server connection: join again, then catch up.
      try {
        await hub.invoke('JoinConversation', [connectionId]);
      } on Object {
        _joined = null;
        return;
      }
      onRefresh();
    });

    return true;
  }

  Future<void> stop() async {
    final id = _joined;
    _joined = null;

    await _eventSub?.cancel();
    await _reconnectSub?.cancel();
    _eventSub = null;
    _reconnectSub = null;

    final hub = _hub;
    if (hub != null && id != null) {
      try {
        await hub.invoke('LeaveConversation', [id]);
      } on Object {
        // The connection may already be gone; the server drops the
        // subscription with it.
      }
    }
  }
}
