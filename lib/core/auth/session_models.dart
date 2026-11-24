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
// Never serialize tokens into logs or browser storage.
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

  bool isUsableAt(DateTime now) {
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
        accessTokenExpiresAt.isAfter(now) &&
        refreshTokenExpiresAt.isAfter(now);
  }
}
