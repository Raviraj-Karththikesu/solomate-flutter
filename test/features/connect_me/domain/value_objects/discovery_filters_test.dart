import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/value_objects/discovery_filters.dart';

void main() {
  group('DiscoveryFilters', () {
    test('default filters are inactive', () {
      final filters = DiscoveryFilters();

      expect(filters.search, isEmpty);
      expect(filters.selectedInterests, isEmpty);
      expect(filters.tripMatch, isFalse);
      expect(filters.nearMe, isFalse);
      expect(filters.hasActiveFilters, isFalse);
    });

    test('search removes unnecessary surrounding spaces', () {
      final filters = DiscoveryFilters(search: '  Hiking  ');

      expect(filters.search, 'Hiking');
      expect(filters.hasSearch, isTrue);
      expect(filters.hasActiveFilters, isTrue);
    });

    test('removes empty and duplicate interests', () {
      final filters = DiscoveryFilters(
        selectedInterests: ['Hiking', ' Hiking ', '', 'Photography'],
      );

      expect(filters.selectedInterests, {'Hiking', 'Photography'});

      expect(filters.hasInterestFilters, isTrue);
    });

    test('selected interests remain immutable', () {
      final interests = ['Hiking'];

      final filters = DiscoveryFilters(selectedInterests: interests);

      interests.add('Culture');

      expect(filters.selectedInterests, {'Hiking'});

      expect(
        () => filters.selectedInterests.add('Nature'),
        throwsUnsupportedError,
      );
    });

    test('trip match is explicitly enabled', () {
      final filters = DiscoveryFilters(tripMatch: true);

      expect(filters.tripMatch, isTrue);
      expect(filters.nearMe, isFalse);
      expect(filters.hasActiveFilters, isTrue);
    });

    test('near me is explicitly enabled', () {
      final filters = DiscoveryFilters(nearMe: true);

      expect(filters.nearMe, isTrue);
      expect(filters.tripMatch, isFalse);
      expect(filters.hasActiveFilters, isTrue);
    });

    test('copyWith preserves unrelated filters', () {
      final original = DiscoveryFilters(
        search: 'Traveler',
        selectedInterests: ['Photography'],
        tripMatch: true,
      );

      final updated = original.copyWith(nearMe: true);

      expect(updated.search, 'Traveler');
      expect(updated.selectedInterests, {'Photography'});
      expect(updated.tripMatch, isTrue);
      expect(updated.nearMe, isTrue);
      expect(original.nearMe, isFalse);
    });

    test('clear resets every filter', () {
      final filters = DiscoveryFilters(
        search: 'Traveler',
        selectedInterests: ['Hiking'],
        tripMatch: true,
        nearMe: true,
      ).clear();

      expect(filters.search, isEmpty);
      expect(filters.selectedInterests, isEmpty);
      expect(filters.tripMatch, isFalse);
      expect(filters.nearMe, isFalse);
      expect(filters.hasActiveFilters, isFalse);
    });
  });
}
