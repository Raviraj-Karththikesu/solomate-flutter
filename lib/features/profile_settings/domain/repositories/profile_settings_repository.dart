import '../entities/profile_details.dart';
import '../entities/traveler_preferences.dart';

abstract interface class ProfileSettingsRepository {
  Future<ProfileDetails> loadProfile();
  Future<ProfileDetails> createProfile(ProfileDraft draft);
  Future<ProfileDetails> updateProfile(ProfileDraft draft, String rowVersion);
  Future<TravelerPreferences> loadPreferences();
  Future<TravelerPreferences> savePreferences(String language, String theme);
  Future<bool> readHelpingMode();
}
