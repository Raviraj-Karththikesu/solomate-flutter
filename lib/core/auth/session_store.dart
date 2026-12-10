import 'dart:async';

import 'package:flutter/foundation.dart';

import 'session_models.dart';

final class SessionStore extends ChangeNotifier {
  /// With [keepWhileRenewable] the traveler stays signed in while the refresh
  /// token is valid; an expired access token is renewed through [renew]
  /// instead of ending the session. Without it, the session ends with the
  /// access token (the original, strict behaviour).
  SessionStore({DateTime Function()? clock, bool keepWhileRenewable = false})
    : _clock = clock ?? _utcNow,
      // Named parameters cannot be private, so the field is assigned here.
      // ignore: prefer_initializing_formals
      _keepWhileRenewable = keepWhileRenewable;

  final DateTime Function() _clock;
  final bool _keepWhileRenewable;

  /// Renews the access token (set by the authentication adapter).
  Future<bool> Function()? renew;
  Future<bool>? _renewing;

  SessionGrant? _grant;
  Timer? _expiryTimer;

  int _sequence = 0;

  int get generation => _sequence;
  int? _pendingAttempt;

  bool _disposed = false;

  static DateTime _utcNow() => DateTime.now().toUtc();

  SessionGrant? get _currentGrant {
    final grant = _grant;

    if (_disposed || grant == null) {
      return null;
    }

    final now = _clock();
    final valid = _keepWhileRenewable
        ? grant.isRenewableAt(now)
        : grant.isUsableAt(now);

    return valid ? grant : null;
  }

  bool get isAuthenticated => _currentGrant != null;

  TravelerIdentity? get identity => _currentGrant?.identity;

  // Reserved for the centralized authorized API boundary.
  // Feature widgets must not read or store this token.
  String? accessTokenForRequest() {
    final grant = _currentGrant;
    return grant != null && grant.accessTokenExpiresAt.isAfter(_clock())
        ? grant.accessToken
        : null;
  }

  /// The access token for a request, renewing it first (once, shared by
  /// concurrent callers) when it has expired or is about to.
  Future<String?> freshAccessToken({
    Duration margin = const Duration(seconds: 30),
  }) async {
    final grant = _currentGrant;
    if (grant == null) return null;
    final renewer = renew;
    if (renewer != null &&
        !grant.accessTokenExpiresAt.isAfter(_clock().add(margin))) {
      final pending = _renewing ??= renewer().whenComplete(
        () => _renewing = null,
      );
      await pending;
    }
    return accessTokenForRequest();
  }

  /// Only for writing the session to the device's encrypted vault.
  SessionGrant? get grantForVault => _currentGrant;

  /// Restores a session saved on this device. Allowed only in
  /// [keepWhileRenewable] mode, with no session or sign-in in progress.
  bool restore(SessionGrant grant) {
    if (_disposed ||
        !_keepWhileRenewable ||
        _grant != null ||
        _pendingAttempt != null ||
        !grant.isRenewableAt(_clock())) {
      return false;
    }
    _sequence++;
    _grant = grant;
    _scheduleExpiry();
    notifyListeners();
    return true;
  }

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
        !_keepWhileRenewable &&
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
