import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';
import 'package:solomate_flutter/features/connect_me/domain/repositories/traveler_repository.dart';
import 'package:solomate_flutter/features/connect_me/domain/value_objects/discovery_filters.dart';
import 'package:solomate_flutter/features/connect_me/application/use_cases/discover_travelers.dart';
import 'package:solomate_flutter/features/connect_me/application/use_cases/get_traveler_details.dart';

class FakeTravelerRepository implements TravelerRepository {
  FakeTravelerRepository(this.traveler);

  final Traveler traveler;

  List<Traveler> travelers = [];
  DiscoveryFilters? lastFilters;
  String? lastTravelerId;
  Object? failure;

  int discoveryCalls = 0;
  int detailsCalls = 0;

  @override
  Future<List<Traveler>> discoverTravelers(DiscoveryFilters filters) async {
    discoveryCalls++;
    lastFilters = filters;

    final error = failure;

    if (error != null) {
      throw error;
    }

    return travelers;
  }

  @override
  Future<Traveler> getTravelerDetails(String travelerId) async {
    detailsCalls++;
    lastTravelerId = travelerId;

    final error = failure;

    if (error != null) {
      throw error;
    }

    return traveler;
  }
}

void main() {
  late Traveler traveler;
  late FakeTravelerRepository repository;

  setUp(() {
    traveler = Traveler(
      id: 'traveler-test-id',
      displayName: 'Test Traveler',
      interests: ['Hiking'],
    );

    repository = FakeTravelerRepository(traveler);
  });

  group('DiscoverTravelers', () {
    test('forwards selected discovery filters', () async {
      repository.travelers = [traveler];

      final filters = DiscoveryFilters(
        search: 'Hiking',
        selectedInterests: ['Photography'],
        tripMatch: true,
        nearMe: true,
      );

      final result = await DiscoverTravelers(repository)(filters);

      expect(repository.discoveryCalls, 1);
      expect(repository.lastFilters, same(filters));
      expect(result.single, same(traveler));

      expect(() => result.clear(), throwsUnsupportedError);
    });

    test('preserves an empty discovery result', () async {
      final result = await DiscoverTravelers(repository)(DiscoveryFilters());

      expect(result, isEmpty);
      expect(repository.discoveryCalls, 1);
    });

    test('propagates repository failure', () async {
      final error = StateError('Discovery unavailable');

      repository.failure = error;

      await expectLater(
        DiscoverTravelers(repository)(DiscoveryFilters()),
        throwsA(same(error)),
      );
    });
  });

  group('GetTravelerDetails', () {
    test('retrieves profile by unique traveler ID', () async {
      final result = await GetTravelerDetails(repository)('traveler-test-id');

      expect(repository.detailsCalls, 1);
      expect(repository.lastTravelerId, 'traveler-test-id');

      expect(result, same(traveler));
    });

    test('rejects empty and whitespace-only IDs', () async {
      for (final id in ['', '   ', '\n\t']) {
        await expectLater(
          GetTravelerDetails(repository)(id),
          throwsArgumentError,
        );
      }

      expect(repository.detailsCalls, 0);
    });

    test('propagates profile retrieval failure', () async {
      final error = StateError('Profile unavailable');

      repository.failure = error;

      await expectLater(
        GetTravelerDetails(repository)('traveler-test-id'),
        throwsA(same(error)),
      );
    });
  });
}
