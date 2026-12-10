import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_models.dart';
import 'session_store.dart';

/// Keeps the traveler's session, and a few one-time flags, on this device.
abstract interface class SessionVault {
  Future<SessionGrant?> readSession();
  Future<void> writeSession(SessionGrant grant);
  Future<void> deleteSession();
  Future<bool> readFlag(String name);
  Future<void> writeFlag(String name);
}

/// The device default: the Android Keystore / iOS Keychain. Browsers get no
/// persistence (tokens never go into browser storage).
SessionVault createDeviceSessionVault() =>
    kIsWeb ? MemorySessionVault() : SecureSessionVault();

final class SecureSessionVault implements SessionVault {
  SecureSessionVault([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _sessionKey = 'solomate.session.v1';
  static const _flagPrefix = 'solomate.flag.';

  final FlutterSecureStorage _storage;

  @override
  Future<SessionGrant?> readSession() async {
    try {
      final raw = await _storage.read(key: _sessionKey);
      if (raw == null) return null;
      final grant = SessionGrant.fromVaultJson(jsonDecode(raw));
      if (grant == null) await deleteSession();
      return grant;
    } on Object {
      // Unreadable (for example restored from a backup on another phone):
      // forget it and ask the traveler to sign in again.
      await deleteSession();
      return null;
    }
  }

  @override
  Future<void> writeSession(SessionGrant grant) async {
    try {
      await _storage.write(
        key: _sessionKey,
        value: jsonEncode(grant.toVaultJson()),
      );
    } on Object {
      // Not fatal: the traveler simply signs in again next launch.
    }
  }

  @override
  Future<void> deleteSession() async {
    try {
      await _storage.delete(key: _sessionKey);
    } on Object {
      // Nothing more to do.
    }
  }

  @override
  Future<bool> readFlag(String name) async {
    try {
      return await _storage.read(key: '$_flagPrefix$name') == 'true';
    } on Object {
      return false;
    }
  }

  @override
  Future<void> writeFlag(String name) async {
    try {
      await _storage.write(key: '$_flagPrefix$name', value: 'true');
    } on Object {
      // Shown again next time at worst.
    }
  }
}

/// In-memory vault for browsers and tests.
final class MemorySessionVault implements SessionVault {
  SessionGrant? session;
  final Set<String> flags = {};

  @override
  Future<SessionGrant?> readSession() async => session;
  @override
  Future<void> writeSession(SessionGrant grant) async => session = grant;
  @override
  Future<void> deleteSession() async => session = null;
  @override
  Future<bool> readFlag(String name) async => flags.contains(name);
  @override
  Future<void> writeFlag(String name) async => flags.add(name);
}

/// Mirrors the session store into the vault: saved while signed in (and on
/// every token renewal), deleted when the session ends.
final class SessionVaultSync {
  SessionVaultSync(this._session, this._vault) {
    _session.addListener(_sync);
    _sync();
  }

  final SessionStore _session;
  final SessionVault _vault;
  String? _savedRefreshToken;
  Future<void> _last = Future<void>.value();

  void _sync() {
    final grant = _session.grantForVault;
    if (grant != null) {
      if (grant.refreshToken == _savedRefreshToken) return;
      _savedRefreshToken = grant.refreshToken;
      _last = _last.then((_) => _vault.writeSession(grant));
    } else if (_savedRefreshToken != null || !_session.isAuthenticated) {
      _savedRefreshToken = null;
      _last = _last.then((_) => _vault.deleteSession());
    }
  }

  /// Completes when pending writes are done (for tests).
  Future<void> get settled => _last;

  void dispose() => _session.removeListener(_sync);
}
