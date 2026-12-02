import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';

void main() {
  group('Traveler entity', () {
    test('preserves supplied traveler information', () {
      final traveler = Traveler(
        id: 'test-traveler-id',
        displayName: 'Test Traveler',
        interests: ['Hiking', 'Photography'],
        rating: 4.8,
        reviewCount: 10,
        isVerified: true,
      );

      expect(traveler.id, 'test-traveler-id');
      expect(traveler.displayName, 'Test Traveler');
      expect(traveler.interests, ['Hiking', 'Photography']);
      expect(traveler.rating, 4.8);
      expect(traveler.reviewCount, 10);
      expect(traveler.isVerified, isTrue);
    });

    test('does not fabricate missing traveler information', () {
      final traveler = Traveler(id: 'test-id', displayName: 'Test Traveler');

      expect(traveler.photoReference, isNull);
      expect(traveler.rating, isNull);
      expect(traveler.reviewCount, isNull);
      expect(traveler.tripMatchPercentage, isNull);
      expect(traveler.isVerified, isNull);
      expect(traveler.isOnline, isNull);
      expect(traveler.interests, isEmpty);
    });

    test('interests remain immutable', () {
      final interests = ['Hiking'];

      final traveler = Traveler(
        id: 'test-id',
        displayName: 'Test Traveler',
        interests: interests,
      );

      interests.add('Culture');

      expect(traveler.interests, ['Hiking']);

      expect(
        () => traveler.interests.add('Photography'),
        throwsUnsupportedError,
      );
    });
  });
}
