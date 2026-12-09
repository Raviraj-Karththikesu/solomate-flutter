import 'package:flutter/material.dart';

import '../../../../core/theme/solo_theme.dart';
import '../../application/use_cases/profile_collections_use_cases.dart';
import '../../domain/entities/profile_collections.dart';
import '../../domain/repositories/profile_collections_repository.dart';
import '../view_models/profile_collections_view_model.dart';
import 'profile_collections_hub_view.dart';

void main() => runApp(const _CollectionsPreviewApp());

/// All preview lists start empty. No fake contacts or saved places are created.
final class _CollectionsPreviewRepository
    implements ProfileCollectionsRepository {
  const _CollectionsPreviewRepository();
  @override
  Future<List<EmergencyContact>> getContacts() async => const [];
  @override
  Future<EmergencyContact> getContact(String contactId) async =>
      throw UnimplementedError('Preview has no persisted contacts.');
  @override
  Future<EmergencyContact> createContact(ContactDraft draft) async =>
      throw UnimplementedError('Preview cannot create contacts.');
  @override
  Future<EmergencyContact> updateContact(String id, ContactDraft draft) async =>
      throw UnimplementedError('Preview cannot update contacts.');
  @override
  Future<void> deleteContact(String id) async =>
      throw UnimplementedError('Preview cannot delete contacts.');
  @override
  Future<List<TravelInterest>> getInterests() async => const [];
  @override
  Future<List<TravelInterest>> replaceInterests(List<String> ids) async =>
      throw UnimplementedError('Preview cannot change interests.');
  @override
  Future<List<SavedPlace>> getSavedPlaces() async => const [];
  @override
  Future<SavedPlace> savePlace(String attractionId) async =>
      throw UnimplementedError('Preview cannot save places.');
  @override
  Future<void> removeSavedPlace(String attractionId) async =>
      throw UnimplementedError('Preview cannot remove saved places.');
}

final class _CollectionsPreviewApp extends StatefulWidget {
  const _CollectionsPreviewApp();
  @override
  State<_CollectionsPreviewApp> createState() => _CollectionsPreviewAppState();
}

final class _CollectionsPreviewAppState extends State<_CollectionsPreviewApp> {
  late final ProfileCollectionsViewModel _vm = ProfileCollectionsViewModel(
    const ProfileCollectionsUseCases(_CollectionsPreviewRepository()),
  );
  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SoloMate Profile Tools Preview',
    theme: SoloTheme.light,
    debugShowCheckedModeBanner: false,
    home: ProfileCollectionsHubView(viewModel: _vm, isPreview: true),
  );
}
