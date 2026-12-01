import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/profile_settings/application/use_cases/profile_collections_use_cases.dart';
import 'package:solomate_flutter/features/profile_settings/domain/entities/profile_collections.dart';
import 'package:solomate_flutter/features/profile_settings/domain/repositories/profile_collections_repository.dart';
import 'package:solomate_flutter/features/profile_settings/presentation/view_models/profile_collections_view_model.dart';
import 'package:solomate_flutter/features/profile_settings/presentation/views/profile_collections_hub_view.dart';

final class _EmptyRepository implements ProfileCollectionsRepository {
  const _EmptyRepository();
  @override
  Future<List<EmergencyContact>> getContacts() async => [];
  @override
  Future<EmergencyContact> getContact(String id) => throw UnimplementedError();
  @override
  Future<EmergencyContact> createContact(ContactDraft draft) =>
      throw UnimplementedError();
  @override
  Future<EmergencyContact> updateContact(String id, ContactDraft draft) =>
      throw UnimplementedError();
  @override
  Future<void> deleteContact(String id) => throw UnimplementedError();
  @override
  Future<List<TravelInterest>> getInterests() async => [];
  @override
  Future<List<TravelInterest>> replaceInterests(List<String> ids) =>
      throw UnimplementedError();
  @override
  Future<List<SavedPlace>> getSavedPlaces() async => [];
  @override
  Future<SavedPlace> savePlace(String id) => throw UnimplementedError();
  @override
  Future<void> removeSavedPlace(String id) => throw UnimplementedError();
}

void main() {
  testWidgets('all three feature-local navigation options are functional', (
    tester,
  ) async {
    final vm = ProfileCollectionsViewModel(
      const ProfileCollectionsUseCases(_EmptyRepository()),
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(home: ProfileCollectionsHubView(viewModel: vm)),
    );
    expect(find.text('Emergency contacts'), findsOneWidget);
    expect(find.text('Saved places'), findsOneWidget);
    expect(find.text('Travel interests'), findsOneWidget);
    await tester.tap(find.text('Saved places'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing saved yet'), findsOneWidget);
    expect(find.text('Add place'), findsNothing);
  });
}
