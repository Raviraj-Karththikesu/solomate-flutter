import 'dart:typed_data';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_transport.dart';
import '../../domain/entities/profile_details.dart';
import '../../domain/entities/traveler_preferences.dart';
import '../../domain/repositories/profile_settings_repository.dart';
import '../dtos/profile_settings_dto.dart';

/// Inject the application's existing SoloServices.protectedApi.
/// Never constructs another API transport, stores credentials or activates login.
final class ProfileSettingsApiRepository implements ProfileSettingsRepository {
  const ProfileSettingsApiRepository(this._client);

  final ApiClient _client;
  static const _profilePath = ['v1', 'me', 'profile', 'details'];
  static const _prefsPath = ['v1', 'me', 'settings', 'preferences'];

  @override
  Future<ProfileDetails> loadProfile() async => ProfileSettingsDto.profile(
    await _client.request(ApiMethod.get, _profilePath),
  );

  @override
  Future<ProfileDetails> createProfile(ProfileDraft draft) async =>
      ProfileSettingsDto.profile(
        await _client.request(
          ApiMethod.post,
          _profilePath,
          body: draft.toJson(),
        ),
      );

  @override
  Future<ProfileDetails> updateProfile(
    ProfileDraft draft,
    String rowVersion,
  ) async => ProfileSettingsDto.profile(
    await _client.request(
      ApiMethod.put,
      _profilePath,
      body: draft.toJson(rowVersion: rowVersion),
    ),
  );

  @override
  Future<TravelerPreferences> loadPreferences() async =>
      ProfileSettingsDto.preferences(
        await _client.request(ApiMethod.get, _prefsPath),
      );

  @override
  Future<TravelerPreferences> savePreferences(
    String language,
    String theme,
  ) async => ProfileSettingsDto.preferences(
    await _client.request(
      ApiMethod.put,
      _prefsPath,
      body: {'preferredLanguageCode': language, 'theme': theme},
    ),
  );

  @override
  Future<bool> readHelpingMode() async => ProfileSettingsDto.helpingMode(
    await _client.request(ApiMethod.get, [
      'v1',
      'me',
      'settings',
      'helping-mode',
    ]),
  );

  @override
  Future<String?> uploadPhoto(
    Uint8List bytes,
    String fileName,
    String contentType,
  ) async {
    final json = await _client.upload(
      ['v1', 'me', 'profile', 'photo'],
      fields: const {},
      fileField: 'File',
      fileName: fileName,
      contentType: contentType,
      bytes: bytes,
    );
    final url = json is Map ? json['photoUrl'] : null;
    return url is String ? url : null;
  }
}
