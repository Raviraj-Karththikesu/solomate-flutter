import '../errors/api_failure.dart';

enum RealtimeConnectionState {
  unavailable,
  disconnected,
  connecting,
  connected,
  reconnecting,
}

/// Common lifecycle contract for an approved realtime adapter.
///
/// Concrete implementations must:
/// - Use the approved HTTPS hub destination.
/// - Require an eligible authenticated session.
/// - Reject untrusted destinations.
/// - Stop when the session is cleared or replaced.
/// - Clear old subscriptions and reject stale events.
/// - Avoid logging credentials.
/// - Dispose connections and resources.
/// - Revalidate authorization after reconnecting.
///
/// Hub methods and event contracts are intentionally
/// excluded until the backend contract is verified.
abstract interface class RealtimeConnection {
  RealtimeConnectionState get state;

  Stream<RealtimeConnectionState> get stateChanges;

  Future<void> connect();

  Future<void> disconnect();

  Future<void> dispose();
}

/// Default production foundation implementation.
///
/// Does not create a socket, send a request, emit fake
/// events or report a successful connection.
final class DisabledRealtimeConnection implements RealtimeConnection {
  const DisabledRealtimeConnection();

  @override
  RealtimeConnectionState get state => RealtimeConnectionState.unavailable;

  @override
  Stream<RealtimeConnectionState> get stateChanges =>
      const Stream<RealtimeConnectionState>.empty();

  @override
  Future<void> connect() async {
    throw const ApiFailure(ApiErrorKind.unavailable);
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> dispose() async {}
}
