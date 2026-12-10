import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/features/profile_settings/application/use_cases/profile_settings_use_cases.dart';
import 'package:solomate_flutter/features/profile_settings/domain/entities/profile_details.dart';
import 'package:solomate_flutter/features/profile_settings/domain/entities/traveler_preferences.dart';
import 'package:solomate_flutter/features/profile_settings/domain/repositories/profile_settings_repository.dart';
import 'package:solomate_flutter/features/profile_settings/presentation/view_models/profile_settings_view_model.dart';

final class _FakeRepository implements ProfileSettingsRepository {
  ProfileDetails? stored;
  int creates = 0;
  int updates = 0;
  final uploads = <String>[];

  @override
  Future<ProfileDetails> loadProfile() async =>
      stored ?? (throw ApiFailure.fromStatus(404));
  @override
  Future<ProfileDetails> createProfile(ProfileDraft draft) async {
    creates++;
    stored = ProfileDetails(
      userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      fullName: 'Test Traveler',
      email: 'test@example.invalid',
      displayName: draft.displayName,
      countryCode: draft.countryCode,
      rowVersion: 'AAAAAAAAAAE=',
      isEmailVerified: false,
    );
    return stored!;
  }

  @override
  Future<ProfileDetails> updateProfile(
    ProfileDraft draft,
    String rowVersion,
  ) async {
    updates++;
    stored = ProfileDetails(
      userId: stored!.userId,
      fullName: stored!.fullName,
      email: stored!.email,
      displayName: draft.displayName,
      countryCode: draft.countryCode,
      rowVersion: 'AAAAAAAAAAI=',
      isEmailVerified: stored!.isEmailVerified,
    );
    return stored!;
  }

  @override
  Future<TravelerPreferences> loadPreferences() async => TravelerPreferences(
    preferredLanguageCode: 'en',
    theme: 'System',
    updatedAtUtc: DateTime.utc(2026),
  );
  @override
  Future<TravelerPreferences> savePreferences(
    String language,
    String theme,
  ) async => TravelerPreferences(
    preferredLanguageCode: language,
    theme: theme,
    updatedAtUtc: DateTime.utc(2026),
  );
  @override
  Future<bool> readHelpingMode() async => false;
  @override
  Future<String?> uploadPhoto(
    Uint8List bytes,
    String fileName,
    String contentType,
  ) async {
    uploads.add('$fileName:$contentType:${bytes.length}');
    return '/api/v1/users/x/photo?v=1';
  }
}

void main() {
  test('initial state never invents profile', () {
    final vm = ProfileSettingsViewModel(
      ProfileSettingsUseCases(_FakeRepository()),
    );
    expect(vm.status, ProfileScreenStatus.idle);
    expect(vm.profile, null);
    vm.dispose();
  });

  test('successful load transitions to ready', () async {
    final repo = _FakeRepository();
    await repo.createProfile(
      const ProfileDraft(displayName: 'Traveler', countryCode: 'LK'),
    );
    final vm = ProfileSettingsViewModel(ProfileSettingsUseCases(repo));
    await vm.load();
    expect(vm.status, ProfileScreenStatus.ready);
    expect(vm.profile?.displayName, 'Traveler');
    vm.dispose();
  });

  test('update carries row version and refreshes it', () async {
    final repo = _FakeRepository();
    await repo.createProfile(
      const ProfileDraft(displayName: 'Traveler', countryCode: 'LK'),
    );
    final vm = ProfileSettingsViewModel(ProfileSettingsUseCases(repo));
    await vm.load();
    expect(
      await vm.save(
        const ProfileDraft(displayName: 'New Traveler', countryCode: 'LK'),
      ),
      true,
    );
    expect(repo.updates, 1);
    expect(vm.profile?.rowVersion, 'AAAAAAAAAAI=');
    vm.dispose();
  });

  test('invalid profile cannot be submitted', () async {
    final repo = _FakeRepository();
    await repo.createProfile(
      const ProfileDraft(displayName: 'Traveler', countryCode: 'LK'),
    );
    final vm = ProfileSettingsViewModel(ProfileSettingsUseCases(repo));
    await vm.load();
    expect(
      await vm.save(const ProfileDraft(displayName: '', countryCode: 'LK')),
      false,
    );
    expect(repo.updates, 0);
    vm.dispose();
  });

  test('preferences save is not a fake appearance activation', () async {
    final repo = _FakeRepository();
    final vm = ProfileSettingsViewModel(ProfileSettingsUseCases(repo));
    expect(await vm.savePreferences('en', 'Dark'), true);
    expect(vm.preferences?.theme, 'Dark');
    vm.dispose();
  });

  test('a new profile is created before its photo is uploaded', () async {
    final repo = _FakeRepository();
    final vm = ProfileSettingsViewModel(ProfileSettingsUseCases(repo));
    await vm.load();
    expect(vm.status, ProfileScreenStatus.missing);
    final saved = await vm.save(
      const ProfileDraft(displayName: 'Traveler', countryCode: 'LK'),
      photo: ProfilePhotoUpload(
        bytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'me.jpg',
        contentType: 'image/jpeg',
      ),
    );
    expect(saved, true);
    expect(repo.creates, 1);
    expect(repo.uploads, ['me.jpg:image/jpeg:3']);
    vm.dispose();
  });
}