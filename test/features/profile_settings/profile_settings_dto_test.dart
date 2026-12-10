import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/profile_settings/infrastructure/dtos/profile_settings_dto.dart';
import 'package:solomate_flutter/features/profile_settings/domain/entities/profile_details.dart';

void main() {
  final valid = <String, Object?>{
    'success': true,
    'data': <String, Object?>{
      'userId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'fullName': 'Test Traveler',
      'email': 'test@example.invalid',
      'displayName': 'Test Traveler',
      'countryCode': 'LK',
      'city': 'Jaffna',
      'bio': null,
      'photoUrl': null,
      'rowVersion': 'AAAAAAAAAAE=',
      'isEmailVerified': true,
    },
  };

  test('valid profile response maps approved fields', () {
    final profile = ProfileSettingsDto.profile(valid);
    expect(profile.displayName, 'Test Traveler');
    expect(profile.rowVersion, 'AAAAAAAAAAE=');
    expect(profile.isEmailVerified, true);
  });

  test('accepts the merged backend relative photo URL', () {
    const url = '/api/v1/users/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/photo?v=0123456789abcdef0123456789abcdef';
    final data = {...(valid['data']! as Map<String, Object?>), 'photoUrl': url};
    expect(ProfileSettingsDto.profile({...valid, 'data': data}).photoUrl, url);
  });

  test('rejects unsafe relative photo URLs and wrong traveler paths', () {
    for (final url in [
      '//example.invalid/api/v1/users/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/photo',
      '/api/v1/users/bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb/photo',
      'javascript:alert(1)',
    ]) {
      final data = {...(valid['data']! as Map<String, Object?>), 'photoUrl': url};
      expect(() => ProfileSettingsDto.profile({...valid, 'data': data}), throwsFormatException);
    }
  });

  test('reject unsuccessful envelope', () {
    expect(
      () =>
          ProfileSettingsDto.profile({'success': false, 'data': valid['data']}),
      throwsFormatException,
    );
  });

  test('reject invalid version', () {
    final bad = <String, Object?>{
      ...valid,
      'data': {...(valid['data']! as Map<String, Object?>), 'rowVersion': ''},
    };
    expect(() => ProfileSettingsDto.profile(bad), throwsFormatException);
  });

  test('reject invalid profile identity', () {
    final bad = <String, Object?>{
      ...valid,
      'data': {
        ...(valid['data']! as Map<String, Object?>),
        'userId': 'invalid',
      },
    };
    expect(() => ProfileSettingsDto.profile(bad), throwsFormatException);
  });

  test('update request includes server rowversion and only allowed fields', () {
    final body = const ProfileDraft(
      displayName: 'Traveler',
      countryCode: 'LK',
    ).toJson(rowVersion: 'AAAAAAAAAAE=');
    expect(body['rowVersion'], 'AAAAAAAAAAE=');
    expect(body.containsKey('userId'), false);
    expect(body.containsKey('photoUrl'), false);
  });

  test('invalid country code is rejected locally', () {
    expect(
      () => const ProfileDraft(
        displayName: 'A',
        countryCode: 'Sri Lanka',
      ).toJson(),
      throwsFormatException,
    );
  });

  test('valid preference envelope is decoded', () {
    final prefs = ProfileSettingsDto.preferences({
      'success': true,
      'data': {
        'preferredLanguageCode': 'en',
        'theme': 'System',
        'updatedAtUtc': '2026-11-25T00:00:00Z',
      },
    });
    expect(prefs.theme, 'System');
  });

  test('missing helping-mode boolean is rejected', () {
    expect(
      () => ProfileSettingsDto.helpingMode({'success': true, 'data': {}}),
      throwsFormatException,
    );
  });
}
