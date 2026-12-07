import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/pack_checker/pack_models.dart';
import 'package:solomate_flutter/features/pack_checker/pack_store.dart';

void main() {
  final disk = <String, String>{};
  PackStore open(String id) => PackStore(
    id,
    read: (k) async => disk[k],
    write: (k, v) async {
      disk[k] = v;
    },
  );
  setUp(disk.clear);
  test('outings preserve safe belongings and warn for a phone fix away from an in-use item', () async {
    final s = open('traveler');
    await s.load();
    final t = s.trip!;
    final hotel = t.items.firstWhere((i) => i.status == PackStatus.atStay);
    final passport = t.items.first;
    s.mode(TravelMode.out);
    final now = DateTime.now();
    expect(t.dueNow(passport, t.checkout), isTrue);
    expect(t.warning(passport), isFalse);
    s.observe(const PackPoint(6.87, 81.04), now);
    s.add(['Camera']);
    final camera = t.items.last;
    s.observe(const PackPoint(6.87, 81.04), now);
    expect(t.warning(camera), isFalse);
    s.observe(const PackPoint(6.89, 81.06), now);
    expect(t.warning(camera), isTrue);
    expect(t.warning(hotel), isFalse);
    expect(t.mode, TravelMode.out);
    s.status(camera, PackStatus.packed);
    expect(t.warning(camera), isFalse);
    s.mode(TravelMode.checkout);
    expect(t.warning(hotel), isTrue);
    expect(t.warning(passport), isTrue);
    expect(t.allSet, isFalse);
    s.status(passport, PackStatus.withMe);
    s.status(hotel, PackStatus.left);
    expect(t.allSet, isTrue);
    expect(t.ready, t.items.length - 1);
    await s.flushed;
  });
  test('offline data, manual location and collection deadline survive reopening per traveler', () async {
    final s = open('one');
    await s.load();
    s.trip!.manualPlace = 'Restaurant';
    s.add(['Notebook', 'Laptop'], quantity: 2);
    final item = s.trip!.items.last;
    expect(item.location, 'Restaurant');
    expect(item.point, isNull);
    s.manualDeparture();
    expect(s.trip!.warning(item), isTrue);
    final due = DateTime(2026, 6, 20, 8);
    s.status(item, PackStatus.handover, holder: 'Reception', due: due);
    expect(
      s.trip!.dueNow(item, due.subtract(const Duration(seconds: 1))),
      isFalse,
    );
    expect(s.trip!.dueNow(item, due), isTrue);
    await s.flushed;
    final again = open('one');
    await again.load();
    final saved = again.trip!.items.last;
    expect(saved.name, 'Laptop');
    expect(saved.category, 'Electronics');
    expect(saved.quantity, 2);
    expect(saved.holder, 'Reception');
    expect(saved.due, due);
    final separate = open('two');
    await separate.load();
    expect(separate.trip!.items.length, 5);
    await separate.flushed;
  });
  test('damaged local data can be retried without overwriting it', () async {
    final s = open('one');
    disk[s.key] = 'bad';
    await s.load();
    expect(s.loadError, isNotNull);
    expect(disk[s.key], 'bad');
    disk.remove(s.key);
    await s.load();
    expect(s.loadError, isNull);
    await s.flushed;
  });
}
