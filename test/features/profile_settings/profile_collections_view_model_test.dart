import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/profile_settings/application/use_cases/profile_collections_use_cases.dart';
import 'package:solomate_flutter/features/profile_settings/domain/entities/profile_collections.dart';
import 'package:solomate_flutter/features/profile_settings/domain/repositories/profile_collections_repository.dart';
import 'package:solomate_flutter/features/profile_settings/presentation/view_models/profile_collections_view_model.dart';

final class _Repository implements ProfileCollectionsRepository {
  static const id = '11111111-1111-4111-8111-111111111111';
  static const id2 = '22222222-2222-4222-8222-222222222222';
  List<EmergencyContact> storedContacts = [];
  List<TravelInterest> storedInterests = [
    const TravelInterest(interestId: id, name: 'Hiking'),
  ];
  List<SavedPlace> storedPlaces = [
    const SavedPlace(
      attractionId: id,
      districtId: id2,
      name: 'A place',
      description: null,
      isActive: true,
    ),
  ];
  int mutations = 0;

  @override
  Future<List<EmergencyContact>> getContacts() async => List.of(storedContacts);
  @override
  Future<EmergencyContact> getContact(String id) async => storedContacts.single;
  @override
  Future<EmergencyContact> createContact(ContactDraft draft) async {
    draft.toJson();
    mutations++;
    final item = EmergencyContact(
      contactId: id,
      name: draft.name,
      phoneNumber: draft.phoneNumber,
      countryCode: draft.countryCode,
    );
    storedContacts.add(item);
    return item;
  }

  @override
  Future<EmergencyContact> updateContact(
    String contactId,
    ContactDraft draft,
  ) async {
    draft.toJson();
    mutations++;
    final item = EmergencyContact(
      contactId: contactId,
      name: draft.name,
      phoneNumber: draft.phoneNumber,
      countryCode: draft.countryCode,
    );
    storedContacts = [item];
    return item;
  }

  @override
  Future<void> deleteContact(String contactId) async {
    mutations++;
    storedContacts.removeWhere((item) => item.contactId == contactId);
  }

  @override
  Future<List<TravelInterest>> getInterests() async => List.of(storedInterests);
  @override
  Future<List<TravelInterest>> replaceInterests(List<String> ids) async {
    mutations++;
    const catalogue = [
      TravelInterest(interestId: id, name: 'Hiking'),
      TravelInterest(interestId: id2, name: 'Beaches'),
    ];
    storedInterests = catalogue
        .where((x) => ids.contains(x.interestId))
        .toList();
    return List.of(storedInterests);
  }

  @override
  Future<List<SavedPlace>> getSavedPlaces() async => List.of(storedPlaces);
  @override
  Future<SavedPlace> savePlace(String attractionId) async =>
      storedPlaces.single;
  @override
  Future<void> removeSavedPlace(String attractionId) async {
    mutations++;
    storedPlaces.removeWhere((item) => item.attractionId == attractionId);
  }
}

void main() {
  test('fresh view model never invents contacts or saved places', () {
    final vm = ProfileCollectionsViewModel(
      ProfileCollectionsUseCases(_Repository()),
    );
    expect(vm.contacts, isEmpty);
    expect(vm.savedPlaces, isEmpty);
    expect(vm.contactsStatus, CollectionStatus.idle);
    vm.dispose();
  });

  test(
    'contacts loading is read only and create changes only own list',
    () async {
      final repo = _Repository();
      final vm = ProfileCollectionsViewModel(ProfileCollectionsUseCases(repo));
      await vm.loadContacts();
      expect(vm.contactsStatus, CollectionStatus.ready);
      expect(repo.mutations, 0);
      expect(
        await vm.createContact(
          const ContactDraft(
            name: 'A',
            phoneNumber: '+94771234567',
            countryCode: 'LK',
          ),
        ),
        true,
      );
      expect(vm.contacts.single.name, 'A');
      await vm.deleteContact(_Repository.id);
      expect(vm.contacts, isEmpty);
      vm.dispose();
    },
  );

  test('invalid contact input never performs a mutation', () async {
    final repo = _Repository();
    final vm = ProfileCollectionsViewModel(ProfileCollectionsUseCases(repo));
    expect(
      await vm.createContact(
        const ContactDraft(name: '', phoneNumber: 'wrong', countryCode: 'LK'),
      ),
      false,
    );
    expect(repo.mutations, 0);
    vm.dispose();
  });

  test('interest replacement cannot introduce unknown catalog IDs', () async {
    final repo = _Repository();
    final vm = ProfileCollectionsViewModel(ProfileCollectionsUseCases(repo));
    await vm.loadInterests();
    expect(await vm.replaceInterests([_Repository.id2]), false);
    expect(repo.mutations, 0);
    expect(await vm.replaceInterests([]), true);
    expect(vm.interests, isEmpty);
    vm.dispose();
  });

  test('new account can save interests from the server catalogue', () async {
    final repo = _Repository()..storedInterests = [];
    final vm = ProfileCollectionsViewModel(ProfileCollectionsUseCases(repo));
    await vm.loadInterests();
    expect(await vm.replaceInterests(
      [_Repository.id2], catalogueIds: [_Repository.id, _Repository.id2],
    ), true);
    expect(vm.interests.single.name, 'Beaches');
    expect(repo.mutations, 1);
    await vm.loadInterests();
    expect(vm.interests.single.interestId, _Repository.id2);
    vm.dispose();
  });

  test('catalogue picker rejects unknown and duplicate IDs', () async {
    final repo = _Repository()..storedInterests = [];
    final vm = ProfileCollectionsViewModel(ProfileCollectionsUseCases(repo));
    await vm.loadInterests();
    expect(await vm.replaceInterests(
      [_Repository.id2], catalogueIds: [_Repository.id],
    ), false);
    expect(await vm.replaceInterests(
      [_Repository.id, _Repository.id], catalogueIds: [_Repository.id],
    ), false);
    expect(repo.mutations, 0);
    expect(vm.mutationError, isNotNull);
    vm.dispose();
  });

  test('saved place removal changes local list only after success', () async {
    final repo = _Repository();
    final vm = ProfileCollectionsViewModel(ProfileCollectionsUseCases(repo));
    await vm.loadSavedPlaces();
    expect(vm.savedPlaces, hasLength(1));
    expect(await vm.removeSavedPlace(_Repository.id), true);
    expect(vm.savedPlaces, isEmpty);
    vm.dispose();
  });
}
