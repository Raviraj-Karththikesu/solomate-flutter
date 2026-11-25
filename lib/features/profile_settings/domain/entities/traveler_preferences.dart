final class TravelerPreferences {
  const TravelerPreferences({
    required this.preferredLanguageCode,
    required this.theme,
    required this.updatedAtUtc,
  });

  final String preferredLanguageCode;
  final String theme;
  final DateTime updatedAtUtc;
}
