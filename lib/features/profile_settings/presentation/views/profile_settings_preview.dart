import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/solo_theme.dart';
import '../../application/use_cases/profile_settings_use_cases.dart';
import '../../domain/entities/profile_details.dart';
import '../../domain/entities/traveler_preferences.dart';
import '../../domain/repositories/profile_settings_repository.dart';
import '../view_models/profile_settings_view_model.dart';
import 'profile_settings_view.dart';
import '../../application/use_cases/profile_collections_use_cases.dart';
import '../../domain/entities/profile_collections.dart';
import '../../domain/repositories/profile_collections_repository.dart';
import '../view_models/profile_collections_view_model.dart';

/// Feature-only mock preview. No live authentication or backend access.
void main() => runApp(const ProfileSettingsPreviewApp());

final class ProfileSettingsPreviewApp extends StatefulWidget {
  const ProfileSettingsPreviewApp({super.key});

  @override
  State<ProfileSettingsPreviewApp> createState() =>
      _ProfileSettingsPreviewAppState();
}

final class _ProfileSettingsPreviewAppState
    extends State<ProfileSettingsPreviewApp> {
  late final ProfileCollectionsViewModel collectionsVm =
      ProfileCollectionsViewModel(
        const ProfileCollectionsUseCases(_EmptyPreviewCollectionsRepository()),
      );
  late final vm = ProfileSettingsViewModel(
    ProfileSettingsUseCases(_PreviewRepository()),
  );

  @override
  void dispose() {
    collectionsVm.dispose();
    vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SoloMate Profile · Design Preview',
    debugShowCheckedModeBanner: false,
    theme: SoloTheme.light,
    home: ProfileSettingsView(
      viewModel: vm,
      isPreview: true,
      collectionsViewModel: collectionsVm,
    ),
  );
}

final class _PreviewRepository implements ProfileSettingsRepository {
  ProfileDetails _profile = const ProfileDetails(
    userId: '00000000-0000-4000-8000-000000000001',
    fullName: 'Preview Traveler',
    email: 'preview@example.invalid',
    displayName: 'Preview Traveler',
    countryCode: 'LK',
    city: 'Sri Lanka',
    bio: 'This is a design preview, not a real traveler profile.',
    rowVersion: 'AAAAAAAAAAE=',
    isEmailVerified: false,
  );

  @override
  Future<ProfileDetails> loadProfile() async => _profile;
  @override
  Future<ProfileDetails> createProfile(ProfileDraft draft) async =>
      updateProfile(draft, _profile.rowVersion);
  @override
  Future<ProfileDetails> updateProfile(
    ProfileDraft draft,
    String rowVersion,
  ) async {
    _profile = ProfileDetails(
      userId: _profile.userId,
      fullName: _profile.fullName,
      email: _profile.email,
      displayName: draft.displayName,
      countryCode: draft.countryCode,
      city: draft.city,
      bio: draft.bio,
      isEmailVerified: false,
      rowVersion: _profile.rowVersion,
    );
    return _profile;
  }

  @override
  Future<TravelerPreferences> loadPreferences() async => TravelerPreferences(
    preferredLanguageCode: 'en',
    theme: 'System',
    updatedAtUtc: DateTime.utc(2026, 1, 1),
  );
  @override
  Future<TravelerPreferences> savePreferences(
    String language,
    String theme,
  ) async => TravelerPreferences(
    preferredLanguageCode: language,
    theme: theme,
    updatedAtUtc: DateTime.utc(2026, 1, 1),
  );
  @override
  Future<bool> readHelpingMode() async => false;
  @override
  Future<String?> uploadPhoto(
    Uint8List bytes,
    String fileName,
    String contentType,
  ) async => null;
}

/// Empty, read-only fixture. No saved data or real authentication is simulated.
final class _EmptyPreviewCollectionsRepository
    implements ProfileCollectionsRepository {
  const _EmptyPreviewCollectionsRepository();

  @override
  Future<List<EmergencyContact>> getContacts() async => const [];

  @override
  Future<EmergencyContact> getContact(String id) =>
      throw StateError('No contact data in preview.');

  @override
  Future<EmergencyContact> createContact(ContactDraft draft) =>
      throw StateError('Preview cannot create contacts.');

  @override
  Future<EmergencyContact> updateContact(String id, ContactDraft draft) =>
      throw StateError('Preview cannot update contacts.');

  @override
  Future<void> deleteContact(String id) =>
      throw StateError('Preview cannot delete contacts.');

  @override
  Future<List<TravelInterest>> getInterests() async => const [];

  @override
  Future<List<TravelInterest>> replaceInterests(List<String> ids) =>
      throw StateError('Preview cannot change interests.');

  @override
  Future<List<SavedPlace>> getSavedPlaces() async => const [];

  @override
  Future<SavedPlace> savePlace(String id) =>
      throw StateError('Preview cannot save places.');

  @override
  Future<void> removeSavedPlace(String id) =>
      throw StateError('Preview cannot remove saved places.');
}
