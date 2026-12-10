abstract final class SoloRoles {
  static const traveler = 'TRAVELER';
  static const administrator = 'SYSTEM_ADMINISTRATOR';
  static const provider = 'SERVICE_PROVIDER';
}

final class TravelerIdentity {
  const TravelerIdentity({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
    required this.isEmailVerified,
  });

  final String userId;
  final String fullName;
  final String email;
  final String role;
  final bool isEmailVerified;
}

// Internal model for an approved authentication adapter.
// This is not a backend wire DTO.
// Never serialize tokens into logs or browser storage; the only place a grant
// is written is the device's encrypted keystore (see session_vault.dart).
final class SessionGrant {
  const SessionGrant({
    required this.identity,
    required this.accessToken,
    required this.refreshToken,
    required this.accessTokenExpiresAt,
    required this.refreshTokenExpiresAt,
  });

  final TravelerIdentity identity;
  final String accessToken;
  final String refreshToken;
  final DateTime accessTokenExpiresAt;
  final DateTime refreshTokenExpiresAt;

  static final _guid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static final _tokenCharacters = RegExp(r'^[\x21-\x7E]+$');

  static bool _validToken(String token) =>
      _tokenCharacters.firstMatch(token)?.group(0) == token;

  /// Usable for requests right now: renewable and the access token is live.
  bool isUsableAt(DateTime now) =>
      isRenewableAt(now) && accessTokenExpiresAt.isAfter(now);

  /// Can still be renewed: everything valid except that the short-lived
  /// access token may already have expired.
  bool isRenewableAt(DateTime now) {
    final id = identity.userId;

    return identity.role == SoloRoles.traveler &&
        identity.isEmailVerified &&
        _guid.firstMatch(id)?.group(0) == id &&
        id != '00000000-0000-0000-0000-000000000000' &&
        identity.fullName.trim().isNotEmpty &&
        identity.email.trim().isNotEmpty &&
        _validToken(accessToken) &&
        _validToken(refreshToken) &&
        accessToken != refreshToken &&
        accessTokenExpiresAt.isUtc &&
        refreshTokenExpiresAt.isUtc &&
        refreshTokenExpiresAt.isAfter(now);
  }

  /// For the encrypted device vault only.
  Map<String, Object?> toVaultJson() => {
    'userId': identity.userId,
    'fullName': identity.fullName,
    'email': identity.email,
    'role': identity.role,
    'isEmailVerified': identity.isEmailVerified,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'accessTokenExpiresAt': accessTokenExpiresAt.toIso8601String(),
    'refreshTokenExpiresAt': refreshTokenExpiresAt.toIso8601String(),
  };

  /// Reads what [toVaultJson] wrote; null for anything malformed.
  static SessionGrant? fromVaultJson(Object? value) {
    if (value is! Map) return null;
    String? text(String key) => value[key] is String ? value[key] as String : null;
    DateTime? time(String key) {
      final raw = text(key);
      final parsed = raw == null ? null : DateTime.tryParse(raw);
      return parsed?.toUtc();
    }

    final userId = text('userId'), fullName = text('fullName'),
        email = text('email'), role = text('role'),
        access = text('accessToken'), refresh = text('refreshToken'),
        accessAt = time('accessTokenExpiresAt'),
        refreshAt = time('refreshTokenExpiresAt'),
        verified = value['isEmailVerified'];
    if (userId == null || fullName == null || email == null ||
        role == null || access == null || refresh == null ||
        accessAt == null || refreshAt == null || verified is! bool) {
      return null;
    }
    return SessionGrant(
      identity: TravelerIdentity(
        userId: userId,
        fullName: fullName,
        email: email,
        role: role,
        isEmailVerified: verified,
      ),
      accessToken: access,
      refreshToken: refresh,
      accessTokenExpiresAt: accessAt,
      refreshTokenExpiresAt: refreshAt,
    );
  }
}
