import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/features/connect_me/domain/entities/traveler.dart';
import 'package:solomate_flutter/features/connect_me/domain/repositories/traveler_repository.dart';
import 'package:solomate_flutter/features/connect_me/domain/value_objects/discovery_filters.dart';
import 'package:solomate_flutter/features/connect_me/application/use_cases/discover_travelers.dart';
import 'package:solomate_flutter/features/connect_me/presentation/view_models/explore_travelers_view_model.dart';

class FakeDiscoveryRepository implements TravelerRepository {
  final List<DiscoveryFilters> calls = [];

  Future<List<Traveler>> Function(DiscoveryFilters) handler = (_) async => [];

  @override
  Future<List<Traveler>> discoverTravelers(DiscoveryFilters filters) {
    calls.add(filters);
    return handler(filters);
  }

  @override
  Future<Traveler> getTravelerDetails(String travelerId) async {
    throw UnimplementedError();
  }
}

void main() {
  late FakeDiscoveryRepository repository;
  late ExploreTravelersViewModel viewModel;
  late Traveler traveler;

  setUp(() {
    repository = FakeDiscoveryRepository();

    viewModel = ExploreTravelersViewModel(DiscoverTravelers(repository));

    traveler = Traveler(id: 'traveler-test-id', displayName: 'Test Traveler');
  });

  tearDown(() {
    viewModel.dispose();
  });

  test('initial state does not fabricate traveler results', () {
    expect(viewModel.travelers, isEmpty);
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.hasLoaded, isFalse);
    expect(viewModel.hasError, isFalse);
    expect(viewModel.isEmpty, isFalse);
    expect(repository.calls, isEmpty);
  });

  test('exposes loading and successful result states', () async {
    final pending = Completer<List<Traveler>>();

    repository.handler = (_) => pending.future;

    final operation = viewModel.load();

    expect(viewModel.isLoading, isTrue);

    pending.complete([traveler]);

    await operation;

    expect(viewModel.isLoading, isFalse);
    expect(viewModel.hasLoaded, isTrue);
    expect(viewModel.travelers.single, same(traveler));
    expect(viewModel.hasError, isFalse);

    expect(() => viewModel.travelers.clear(), throwsUnsupportedError);
  });

  test('represents successful empty results', () async {
    await viewModel.load();

    expect(viewModel.hasLoaded, isTrue);
    expect(viewModel.isEmpty, isTrue);
    expect(viewModel.hasError, isFalse);
  });

  test('exposes failure and permits retry', () async {
    final failure = StateError('Discovery unavailable');

    repository.handler = (_) async => throw failure;

    await viewModel.load();

    expect(viewModel.error, same(failure));
    expect(viewModel.hasError, isTrue);
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.isEmpty, isFalse);

    repository.handler = (_) async => [traveler];

    await viewModel.refresh();

    expect(viewModel.hasError, isFalse);
    expect(viewModel.travelers.single, same(traveler));
  });

  test('forwards filters and preserves unrelated selections', () async {
    await viewModel.setSearch('  Hiking  ');
    await viewModel.setInterests(['Photography']);
    await viewModel.setTripMatch(true);
    await viewModel.setNearMe(true);

    final filters = repository.calls.last;

    expect(filters.search, 'Hiking');
    expect(filters.selectedInterests, {'Photography'});
    expect(filters.tripMatch, isTrue);
    expect(filters.nearMe, isTrue);
    expect(repository.calls.length, 4);
  });

  test('clears every selected filter', () async {
    await viewModel.applyFilters(
      DiscoveryFilters(
        search: 'Hiking',
        selectedInterests: ['Nature'],
        tripMatch: true,
        nearMe: true,
      ),
    );

    await viewModel.clearFilters();

    expect(viewModel.filters.hasActiveFilters, isFalse);
    expect(repository.calls.last.hasActiveFilters, isFalse);
  });

  test('older responses cannot overwrite latest search', () async {
    final oldResult = Completer<List<Traveler>>();
    final newResult = Completer<List<Traveler>>();

    repository.handler = (filters) {
      return filters.search == 'old' ? oldResult.future : newResult.future;
    };

    final oldOperation = viewModel.setSearch('old');
    final newOperation = viewModel.setSearch('new');

    newResult.complete([traveler]);
    await newOperation;

    oldResult.complete([]);
    await oldOperation;

    expect(viewModel.filters.search, 'new');
    expect(viewModel.travelers.single, same(traveler));
    expect(viewModel.isLoading, isFalse);
  });

  test('older failures cannot replace latest success', () async {
    final oldResult = Completer<List<Traveler>>();

    repository.handler = (filters) {
      return filters.search == 'old'
          ? oldResult.future
          : Future.value([traveler]);
    };

    final oldOperation = viewModel.setSearch('old');

    await viewModel.setSearch('new');

    oldResult.completeError(StateError('Old request failed'));

    await oldOperation;

    expect(viewModel.hasError, isFalse);
    expect(viewModel.travelers.single, same(traveler));
  });

  test('late results are ignored after disposal', () async {
    final pending = Completer<List<Traveler>>();

    repository.handler = (_) => pending.future;

    final isolated = ExploreTravelersViewModel(DiscoverTravelers(repository));

    int notifications = 0;

    isolated.addListener(() {
      notifications++;
    });

    final operation = isolated.load();

    expect(notifications, 1);

    isolated.dispose();

    pending.complete([traveler]);

    await operation;

    expect(notifications, 1);
    expect(isolated.travelers, isEmpty);

    await isolated.load();

    expect(repository.calls.length, 1);
  });
}
