import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_transport.dart';
import '../../domain/entities/profile_collections.dart';
import '../../domain/repositories/profile_collections_repository.dart';
import '../dtos/profile_collections_dto.dart';

/// Uses only the app's injected protected API client; no independent HTTP client.
final class ProfileCollectionsApiRepository
    implements ProfileCollectionsRepository {
  const ProfileCollectionsApiRepository(this._client);
  final ApiClient _client;

  static const _base = ['v1', 'me'];
  static const _contacts = [..._base, 'emergency-contacts'];
  static const _interests = [..._base, 'interests'];
  static const _saved = [..._base, 'saved-places'];

  @override
  Future<List<EmergencyContact>> getContacts() async =>
      ProfileCollectionsDto.contacts(
        await _client.request(ApiMethod.get, _contacts),
      );

  @override
  Future<EmergencyContact> getContact(String contactId) async =>
      ProfileCollectionsDto.contact(
        await _client.request(ApiMethod.get, [
          ..._contacts,
          ProfileCollectionsDto.validateId(contactId),
        ]),
      );

  @override
  Future<EmergencyContact> createContact(ContactDraft draft) async =>
      ProfileCollectionsDto.contact(
        await _client.request(ApiMethod.post, _contacts, body: draft.toJson()),
      );

  @override
  Future<EmergencyContact> updateContact(
    String contactId,
    ContactDraft draft,
  ) async => ProfileCollectionsDto.contact(
    await _client.request(ApiMethod.put, [
      ..._contacts,
      ProfileCollectionsDto.validateId(contactId),
    ], body: draft.toJson()),
  );

  @override
  Future<void> deleteContact(String contactId) async {
    await _client.request(ApiMethod.delete, [
      ..._contacts,
      ProfileCollectionsDto.validateId(contactId),
    ]);
  }

  @override
  Future<List<TravelInterest>> getInterests() async =>
      ProfileCollectionsDto.interests(
        await _client.request(ApiMethod.get, _interests),
      );

  @override
  Future<List<TravelInterest>> replaceInterests(
    List<String> interestIds,
  ) async => ProfileCollectionsDto.interests(
    await _client.request(
      ApiMethod.put,
      _interests,
      body: {
        'interestIds': ProfileCollectionsDto.validateInterestIds(interestIds),
      },
    ),
  );

  @override
  Future<List<SavedPlace>> getSavedPlaces() async =>
      ProfileCollectionsDto.savedPlaces(
        await _client.request(ApiMethod.get, _saved),
      );

  @override
  Future<SavedPlace> savePlace(String attractionId) async =>
      ProfileCollectionsDto.savedPlace(
        await _client.request(ApiMethod.put, [
          ..._saved,
          ProfileCollectionsDto.validateId(attractionId),
        ]),
      );

  @override
  Future<void> removeSavedPlace(String attractionId) async {
    await _client.request(ApiMethod.delete, [
      ..._saved,
      ProfileCollectionsDto.validateId(attractionId),
    ]);
  }
}
