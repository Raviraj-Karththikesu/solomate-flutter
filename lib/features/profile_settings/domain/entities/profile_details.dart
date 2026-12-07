/// Immutable, traveler-owned profile projection from the approved backend.
final class ProfileDetails {
  const ProfileDetails({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.displayName,
    required this.countryCode,
    required this.rowVersion,
    required this.isEmailVerified,
    this.city,
    this.bio,
    this.photoUrl,
  });

  final String userId;
  final String fullName;
  final String email;
  final String displayName;
  final String countryCode;
  final String? city;
  final String? bio;
  final String? photoUrl;
  final bool isEmailVerified;
  final String rowVersion;
}

/// Wire mutation fields; account identity and image storage are never changed here.
final class ProfileDraft {
  const ProfileDraft({
    required this.displayName,
    required this.countryCode,
    this.city,
    this.bio,
  });

  final String displayName;
  final String countryCode;
  final String? city;
  final String? bio;

  Map<String, Object?> toJson({String? rowVersion}) {
    final name = displayName.trim();
    final country = countryCode.trim();
    final cityValue = city?.trim();
    final bioValue = bio?.trim();
    if (name.isEmpty ||
        name.length > 120 ||
        !RegExp(r'^[A-Z]{2}$').hasMatch(country) ||
        (cityValue?.length ?? 0) > 100 ||
        (bioValue?.length ?? 0) > 500) {
      throw const FormatException('Invalid profile fields.');
    }
    return <String, Object?>{
      'displayName': name,
      'countryCode': country,
      'city': cityValue == '' ? null : cityValue,
      'bio': bioValue == '' ? null : bioValue,
      'rowVersion': ?rowVersion,
    };
  }
}
