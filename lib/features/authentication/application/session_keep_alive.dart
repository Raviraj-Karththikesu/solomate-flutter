// Named constructor parameters cannot be private, so the fields are assigned explicitly.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import '../../../core/auth/session_store.dart';
import '../domain/repositories/authentication_repository.dart';

/// Renews the traveler session shortly before the access token expires
/// (15 minutes on the backend), so signed-in users are not dropped while the
/// refresh token (7 days) is still valid.
final class SessionKeepAlive {
  SessionKeepAlive({
    required SessionStore session,
    required AuthenticationRepository repository,
    Duration lead = const Duration(seconds: 60),
    DateTime Function()? clock,
  }) : _session = session,
       _repository = repository,
       _lead = lead,
       _clock = clock ?? _utcNow {
    _session.addListener(_reschedule);
    _reschedule();
  }

  final SessionStore _session;
  final AuthenticationRepository _repository;
  final Duration _lead;
  final DateTime Function() _clock;

  Timer? _timer;
  bool _refreshing = false;
  bool _disposed = false;

  static DateTime _utcNow() => DateTime.now().toUtc();

  void _reschedule() {
    _timer?.cancel();
    _timer = null;

    final expiresAt = _session.accessTokenExpiresAt;
    if (_disposed || expiresAt == null || _refreshing) {
      return;
    }

    var delay = expiresAt.subtract(_lead).difference(_clock());
    if (delay.isNegative) {
      delay = Duration.zero;
    }
    _timer = Timer(delay, _refresh);
  }

  Future<void> _refresh() async {
    if (_disposed || _refreshing || !_session.isAuthenticated) {
      return;
    }
    _refreshing = true;
    try {
      await _repository.refreshSession();
    } finally {
      _refreshing = false;
      // A successful rotation already notified listeners while _refreshing was
      // set, so schedule the next renewal explicitly.
      _reschedule();
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _session.removeListener(_reschedule);
  }
}
