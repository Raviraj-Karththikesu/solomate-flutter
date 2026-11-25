import '../entities/profile_collections.dart';

abstract interface class ProfileCollectionsRepository {
  Future<List<EmergencyContact>> getContacts();
  Future<EmergencyContact> getContact(String contactId);
  Future<EmergencyContact> createContact(ContactDraft draft);
  Future<EmergencyContact> updateContact(String contactId, ContactDraft draft);
  Future<void> deleteContact(String contactId);

  /// The backend currently returns selected interests, not the entire catalogue.
  Future<List<TravelInterest>> getInterests();
  Future<List<TravelInterest>> replaceInterests(List<String> interestIds);

  Future<List<SavedPlace>> getSavedPlaces();
  Future<SavedPlace> savePlace(String attractionId);
  Future<void> removeSavedPlace(String attractionId);
}
