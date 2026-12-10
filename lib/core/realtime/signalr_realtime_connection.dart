import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../auth/session_store.dart';
import '../errors/api_failure.dart';
import 'realtime_connection.dart';

/// One event pushed by the hub. Events carry no private message content: the
/// Connect Me hub only says "refresh", and the data is then read over REST.
final class RealtimeEvent {
  const RealtimeEvent(this.name);

  final String name;
}

/// A realtime connection that can also call hub methods and deliver events.
abstract interface class HubRealtimeConnection implements RealtimeConnection {
  Stream<RealtimeEvent> get events;

  /// Fires after the hub reconnects on its own, so subscribers can rejoin
  /// their conversations and re-read anything they missed.
  Stream<void> get reconnected;

  Future<Object?> invoke(String method, [List<Object> arguments = const []]);
}

/// The SignalR adapter for the approved chat hub (`/hubs/chat`).
///
/// - Authenticates with the single application session; the token is read at
///   each negotiation and is never stored here.
/// - Web uses long polling because browsers cannot set headers on a WebSocket;
///   mobile uses WebSockets.
/// - Stops when the session is cleared or replaced.
/// - Reconnects with backoff after a network loss; the hub re-checks the token
///   and the session on every connection.
final class SignalRRealtimeConnection implements HubRealtimeConnection {
  SignalRRealtimeConnection({
    required this.hubUri,
    required this.session,
    this.useLongPolling = kIsWeb,
  }) {
    session.addListener(_sessionChanged);
  }

  final Uri hubUri;
  final SessionStore session;
  final bool useLongPolling;

  final _states = StreamController<RealtimeConnectionState>.broadcast();
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _reconnected = StreamController<void>.broadcast();

  HubConnection? _hub;
  RealtimeConnectionState _state = RealtimeConnectionState.disconnected;
  int _generation = 0;
  bool _disposed = false;

  static const _eventNames = ['ConnectMeRefreshRequired'];

  @override
  RealtimeConnectionState get state => _state;

  @override
  Stream<RealtimeConnectionState> get stateChanges => _states.stream;

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<void> get reconnected => _reconnected.stream;

  void _set(RealtimeConnectionState value) {
    if (_state == value || _disposed) return;
    _state = value;
    _states.add(value);
  }

  void _sessionChanged() {
    if (!session.isAuthenticated) unawaited(disconnect());
  }

  @override
  Future<void> connect() async {
    if (_disposed) throw const ApiFailure(ApiErrorKind.unavailable);
    if (_state == RealtimeConnectionState.connected ||
        _state == RealtimeConnectionState.connecting) {
      return;
    }
    if (!session.isAuthenticated) {
      throw const ApiFailure(ApiErrorKind.unauthorized);
    }

    final generation = ++_generation;
    _set(RealtimeConnectionState.connecting);

    final hub = HubConnectionBuilder()
        .withUrl(
          hubUri.toString(),
          options: HttpConnectionOptions(
            accessTokenFactory: () async =>
                await session.freshAccessToken() ?? '',
            transport: useLongPolling
                ? HttpTransportType.LongPolling
                : HttpTransportType.WebSockets,
            logMessageContent: false,
          ),
        )
        .withAutomaticReconnect(
          retryDelays: const [0, 2000, 5000, 10000, 30000],
        )
        .build();

    for (final name in _eventNames) {
      hub.on(name, (_) {
        if (generation == _generation && !_events.isClosed) {
          _events.add(RealtimeEvent(name));
        }
      });
    }

    hub.onreconnecting(({error}) {
      if (generation == _generation) {
        _set(RealtimeConnectionState.reconnecting);
      }
    });
    hub.onreconnected(({connectionId}) {
      if (generation != _generation) return;
      _set(RealtimeConnectionState.connected);
      if (!_reconnected.isClosed) _reconnected.add(null);
    });
    hub.onclose(({error}) {
      if (generation == _generation) {
        _set(RealtimeConnectionState.disconnected);
      }
    });

    _hub = hub;

    try {
      await hub.start();
    } on Object {
      if (generation == _generation) {
        _hub = null;
        _set(RealtimeConnectionState.disconnected);
      }
      throw const ApiFailure(ApiErrorKind.unavailable);
    }

    if (generation != _generation || !session.isAuthenticated) {
      // The session ended while connecting: do not leave a live connection.
      await hub.stop();
      return;
    }

    _set(RealtimeConnectionState.connected);
  }

  @override
  Future<Object?> invoke(
    String method, [
    List<Object> arguments = const [],
  ]) async {
    final hub = _hub;
    if (hub == null || _state != RealtimeConnectionState.connected) {
      throw const ApiFailure(ApiErrorKind.unavailable);
    }

    return hub.invoke(method, args: arguments);
  }

  @override
  Future<void> disconnect() async {
    _generation++;
    final hub = _hub;
    _hub = null;
    _set(RealtimeConnectionState.disconnected);

    try {
      await hub?.stop();
    } on Object {
      // Already closed.
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    session.removeListener(_sessionChanged);
    await disconnect();
    _disposed = true;
    await _states.close();
    await _events.close();
    await _reconnected.close();
  }
}
