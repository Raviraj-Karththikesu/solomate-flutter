import '../../domain/entities/profile_collections.dart';
import '../../domain/repositories/profile_collections_repository.dart';

final class ProfileCollectionsUseCases {
  const ProfileCollectionsUseCases(this.repository);

  final ProfileCollectionsRepository repository;

  Future<List<EmergencyContact>> getContacts() => repository.getContacts();
  Future<EmergencyContact> createContact(ContactDraft draft) =>
      repository.createContact(draft);
  Future<EmergencyContact> updateContact(String id, ContactDraft draft) =>
      repository.updateContact(id, draft);
  Future<void> deleteContact(String id) => repository.deleteContact(id);

  Future<List<TravelInterest>> getInterests() => repository.getInterests();
  Future<List<TravelInterest>> replaceInterests(List<String> ids) =>
      repository.replaceInterests(ids);

  Future<List<SavedPlace>> getSavedPlaces() => repository.getSavedPlaces();
  Future<void> removeSavedPlace(String id) => repository.removeSavedPlace(id);
}
