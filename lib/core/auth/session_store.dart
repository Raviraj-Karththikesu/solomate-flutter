import 'dart:async';

import 'package:flutter/foundation.dart';

import 'session_models.dart';

final class SessionStore extends ChangeNotifier {
  SessionStore({DateTime Function()? clock}) : _clock = clock ?? _utcNow;

  final DateTime Function() _clock;

  SessionGrant? _grant;
  Timer? _expiryTimer;

  int _sequence = 0;

  int get generation => _sequence;
  int? _pendingAttempt;

  bool _disposed = false;

  static DateTime _utcNow() => DateTime.now().toUtc();

  SessionGrant? get _currentGrant {
    final grant = _grant;

    if (_disposed || grant == null || !grant.isUsableAt(_clock())) {
      return null;
    }

    return grant;
  }

  bool get isAuthenticated => _currentGrant != null;

  TravelerIdentity? get identity => _currentGrant?.identity;

  // Reserved for the centralized authorized API boundary.
  // Feature widgets must not read or store this token.
  String? accessTokenForRequest() => _currentGrant?.accessToken;

  // Reserved for the authentication adapter (refresh rotation and logout).
  String? refreshTokenForRotation() => _currentGrant?.refreshToken;

  DateTime? get accessTokenExpiresAt => _currentGrant?.accessTokenExpiresAt;

  /// Replaces the current grant with a rotated one for the same traveler
  /// without ending the session (the generation is unchanged, so open
  /// protected routes stay authorized). Only the authentication adapter may
  /// call this, after validating the refresh response.
  bool rotateAuthentication(SessionGrant next) {
    final current = _currentGrant;

    if (current == null ||
        _pendingAttempt != null ||
        next.identity.userId != current.identity.userId ||
        next.identity.role != current.identity.role ||
        next.refreshToken == current.refreshToken ||
        !next.isUsableAt(_clock())) {
      return false;
    }

    _grant = next;

    _scheduleExpiry();

    notifyListeners();

    return true;
  }

  int beginAuthentication() {
    if (_disposed) {
      throw StateError('Session store is disposed.');
    }

    final hadSession = _grant != null;

    _expiryTimer?.cancel();
    _expiryTimer = null;
    _grant = null;

    final attempt = ++_sequence;
    _pendingAttempt = attempt;

    if (hadSession) {
      notifyListeners();
    }

    return attempt;
  }

  // Only the approved authentication adapter may call this
  // after validating the actual authenticated server response.
  bool acceptAuthentication(int attempt, SessionGrant grant) {
    if (_disposed || _pendingAttempt != attempt) {
      return false;
    }

    _pendingAttempt = null;

    if (!grant.isUsableAt(_clock())) {
      return false;
    }

    _grant = grant;

    _scheduleExpiry();

    notifyListeners();

    return true;
  }

  void _scheduleExpiry() {
    _expiryTimer?.cancel();

    final grant = _grant;

    if (grant == null || _disposed) {
      return;
    }

    final expiry =
        grant.accessTokenExpiresAt.isBefore(grant.refreshTokenExpiresAt)
        ? grant.accessTokenExpiresAt
        : grant.refreshTokenExpiresAt;

    final remaining = expiry.difference(_clock());

    _expiryTimer = Timer(remaining.isNegative ? Duration.zero : remaining, () {
      if (_disposed) {
        return;
      }

      if (_currentGrant == null) {
        clear();
      } else {
        _scheduleExpiry();
      }
    });
  }

  void clear() {
    if (_disposed) {
      return;
    }

    _sequence++;

    final hadSession = _grant != null;

    _pendingAttempt = null;

    _expiryTimer?.cancel();
    _expiryTimer = null;

    _grant = null;

    if (hadSession) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }

    _disposed = true;

    _expiryTimer?.cancel();
    _expiryTimer = null;

    _grant = null;
    _pendingAttempt = null;

    super.dispose();
  }
}
