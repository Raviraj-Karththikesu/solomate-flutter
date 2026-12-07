import 'dart:typed_data';

import '../../domain/entities/profile_details.dart';
import '../../domain/entities/traveler_preferences.dart';
import '../../domain/repositories/profile_settings_repository.dart';

/// No BuildContext, credential handling or network client inside use cases.
final class ProfileSettingsUseCases {
  const ProfileSettingsUseCases(this.repository);

  final ProfileSettingsRepository repository;

  Future<ProfileDetails> getProfile() => repository.loadProfile();
  Future<ProfileDetails> create(ProfileDraft draft) =>
      repository.createProfile(draft);
  Future<ProfileDetails> update(ProfileDraft draft, String rowVersion) =>
      repository.updateProfile(draft, rowVersion);
  Future<TravelerPreferences> getPreferences() => repository.loadPreferences();
  Future<TravelerPreferences> savePreferences(String language, String theme) =>
      repository.savePreferences(language, theme);
  Future<bool> getHelpingMode() => repository.readHelpingMode();
  Future<String?> uploadPhoto(
    Uint8List bytes,
    String fileName,
    String contentType,
  ) => repository.uploadPhoto(bytes, fileName, contentType);
}
