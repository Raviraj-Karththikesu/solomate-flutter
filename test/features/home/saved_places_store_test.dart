import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/home/application/saved_places_store.dart';
import 'package:solomate_flutter/features/home/presentation/widgets/destination_photo.dart';
import 'package:solomate_flutter/features/profile_settings/domain/entities/profile_collections.dart';
import 'package:solomate_flutter/features/profile_settings/domain/repositories/profile_collections_repository.dart';

final class _FakeRepository implements ProfileCollectionsRepository {
  _FakeRepository({this.failWrites = false});

  bool failWrites;
  final List<String> saved = ['a1'];

  @override
  Future<List<SavedPlace>> getSavedPlaces() async => [
    for (final id in saved)
      SavedPlace(
        attractionId: id,
        districtId: 'd',
        name: id,
        description: null,
        isActive: true,
      ),
  ];

  @override
  Future<SavedPlace> savePlace(String attractionId) async {
    if (failWrites) throw Exception('offline');
    saved.add(attractionId);
    return SavedPlace(
      attractionId: attractionId,
      districtId: 'd',
      name: attractionId,
      description: null,
      isActive: true,
    );
  }

  @override
  Future<void> removeSavedPlace(String attractionId) async {
    if (failWrites) throw Exception('offline');
    saved.remove(attractionId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('loads saved ids and reports the count', () async {
    final store = SavedPlacesStore(_FakeRepository());
    await store.load();

    expect(store.isLoaded, isTrue);
    expect(store.count, 1);
    expect(store.isSaved('a1'), isTrue);
  });

  test('toggle saves then removes and keeps the count in sync', () async {
    final repository = _FakeRepository();
    final store = SavedPlacesStore(repository);
    await store.load();

    expect(await store.toggle('b2'), isNull);
    expect(store.isSaved('b2'), isTrue);
    expect(store.count, 2);

    expect(await store.toggle('a1'), isNull);
    expect(store.isSaved('a1'), isFalse);
    expect(repository.saved, ['b2']);
  });

  test('a failed save is rolled back and explained', () async {
    final store = SavedPlacesStore(_FakeRepository(failWrites: true));
    await store.load();

    final problem = await store.toggle('b2');

    expect(problem, isNotNull);
    expect(store.isSaved('b2'), isFalse);
    expect(store.count, 1);

    final removal = await store.toggle('a1');
    expect(removal, isNotNull);
    expect(store.isSaved('a1'), isTrue);
  });

  test('destination photos map known places and fall back otherwise', () {
    expect(destinationAsset('Nine Arch Bridge'), endsWith('dest_ella.jpg'));
    expect(destinationAsset('Galle Fort'), endsWith('dest_galle.jpg'));
    expect(
      destinationAsset('Temple of the Sacred Tooth Relic'),
      endsWith('dest_kandy.jpg'),
    );
    expect(destinationAsset('Somewhere new'), endsWith('dest_default.jpg'));
  });
}
