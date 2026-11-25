import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/profile_settings/domain/entities/profile_collections.dart';
import 'package:solomate_flutter/features/profile_settings/infrastructure/dtos/profile_collections_dto.dart';

void main() {
  const id1 = '11111111-1111-4111-8111-111111111111';
  const id2 = '22222222-2222-4222-8222-222222222222';

  test('valid emergency contact list maps approved fields', () {
    final list = ProfileCollectionsDto.contacts({
      'success': true,
      'data': [
        {
          'contactId': id1,
          'name': 'Emergency Person',
          'phoneNumber': '+94771234567',
          'countryCode': 'LK',
        },
      ],
    });
    expect(list.single.contactId, id1);
    expect(list.single.countryCode, 'LK');
  });

  test('invalid envelope and owner-supplied identifiers are rejected', () {
    expect(
      () => ProfileCollectionsDto.contacts({'success': false, 'data': []}),
      throwsFormatException,
    );
    expect(
      () => const ContactDraft(
        name: 'A',
        phoneNumber: 'invalid',
        countryCode: 'LK',
      ).toJson(),
      throwsFormatException,
    );
    final draft = const ContactDraft(
      name: 'A',
      phoneNumber: '+94771234567',
      countryCode: 'LK',
    ).toJson();
    expect(draft.containsKey('ownerUserId'), false);
  });

  test('saved place maps status without inventing photos or price', () {
    final places = ProfileCollectionsDto.savedPlaces({
      'success': true,
      'data': [
        {
          'attractionId': id1,
          'districtId': id2,
          'name': 'Known Place',
          'description': null,
          'isActive': false,
        },
      ],
    });
    expect(places.single.isActive, false);
    expect(places.single.description, null);
  });

  test('selected interests parse only approved fields', () {
    final selected = ProfileCollectionsDto.interests({
      'success': true,
      'data': [
        {'interestId': id1, 'name': 'Hiking'},
      ],
    });
    expect(selected.single.name, 'Hiking');
  });

  test('reject duplicate and invalid interest identifiers', () {
    expect(
      () => ProfileCollectionsDto.validateInterestIds([id1, id1]),
      throwsFormatException,
    );
    expect(
      () => ProfileCollectionsDto.validateInterestIds(['not-a-guid']),
      throwsFormatException,
    );
  });

  test('empty collections are truthfully empty', () {
    expect(
      ProfileCollectionsDto.contacts({'success': true, 'data': []}),
      isEmpty,
    );
    expect(
      ProfileCollectionsDto.interests({'success': true, 'data': []}),
      isEmpty,
    );
    expect(
      ProfileCollectionsDto.savedPlaces({'success': true, 'data': []}),
      isEmpty,
    );
  });
}
