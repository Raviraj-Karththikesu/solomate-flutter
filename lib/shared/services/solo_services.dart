import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/auth/authenticated_api_transport.dart';
import '../../core/auth/session_store.dart';
import '../../core/config/api_config.dart';
import '../../core/errors/api_failure.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_transport.dart';
import '../../core/network/http_api_transport.dart';
import '../../core/realtime/realtime_config.dart';
import '../../core/realtime/realtime_connection.dart';
import '../../core/realtime/signalr_realtime_connection.dart';

/// Owns the application-wide common infrastructure.
///
/// The current application always uses the disabled factory.
/// Only the project lead may activate a verified API origin.
final class SoloServices {
  SoloServices.disabled() : this._(SessionStore(), null, null, null);

  /// Reserved for explicitly approved API integration.
  /// This factory does not initiate any network requests.
  factory SoloServices.forApprovedApi(ApiConfig config) {
    final transport = HttpApiTransport(config);

    return SoloServices._(
      // Stay signed in while the refresh token is valid; renew as needed.
      SessionStore(keepWhileRenewable: true),
      config,
      transport,
      transport.close,
      realtimeEnabled: true,
    );
  }

  @visibleForTesting
  SoloServices.forTesting(ApiConfig config, ApiTransport transport)
    : this._(SessionStore(), config, transport, null);

  SoloServices._(
    this.session,
    ApiConfig? config,
    ApiTransport? transport,
    this._closeTransport, {
    bool realtimeEnabled = false,
  }) {
    // Only the approved-API factory gets a live chat adapter; it still does
    // not connect until a signed-in feature asks it to.
    realtime = realtimeEnabled && config != null
        ? SignalRRealtimeConnection(
            hubUri: RealtimeConfig(config).chatHubUri,
            session: session,
          )
        : const DisabledRealtimeConnection();

    final scopedTransport = transport == null
        ? null
        : _ServiceLifetimeTransport(transport, () => _disposed);

    publicApi = ApiClient(config: config, transport: scopedTransport);

    protectedApi = ApiClient(
      config: config,
      transport: config == null || scopedTransport == null
          ? null
          : AuthenticatedApiTransport(config, session, scopedTransport),
    );
  }

  final SessionStore session;

  /// For approved public endpoints only.
  /// Do not use this client for protected feature requests.
  late final ApiClient publicApi;

  /// Uses the single application SessionStore.
  late final ApiClient protectedApi;

  late final RealtimeConnection realtime;

  final VoidCallback? _closeTransport;

  bool _disposed = false;

  void dispose() {
    if (_disposed) {
      return;
    }

    _disposed = true;

    session.dispose();

    _closeTransport?.call();

    unawaited(realtime.dispose());
  }
}

final class _ServiceLifetimeTransport implements ApiTransport {
  _ServiceLifetimeTransport(this._inner, this._isDisposed);

  final ApiTransport _inner;
  final bool Function() _isDisposed;

  void _ensureAvailable() {
    if (_isDisposed()) {
      throw const ApiFailure(ApiErrorKind.unavailable);
    }
  }

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    _ensureAvailable();

    final response = await _inner.send(request);

    _ensureAvailable();

    return response;
  }
}
