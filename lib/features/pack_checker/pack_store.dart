import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'pack_models.dart';
import 'storage_native.dart'
    if (dart.library.js_interop) 'storage_web.dart'
    as disk;

class PackStore extends ChangeNotifier {
  PackStore(
    this.traveler, {
    this.read = disk.readPack,
    this.write = disk.writePack,
  });
  final String traveler;
  final Future<String?> Function(String) read;
  final Future<void> Function(String, String) write;
  String get key => base64Url.encode(utf8.encode(traveler));
  PackTrip? trip;
  String? loadError, saveError;
  Future<void> _writes = Future.value();
  Future<void> get flushed => _writes;
  bool _closed = false;
  int _sequence = 0;
  PackPoint? phone;
  DateTime? lastFix;
  PackPoint? get recentPhone =>
      lastFix != null &&
          DateTime.now().difference(lastFix!) < const Duration(minutes: 5)
      ? phone
      : null;
  void _notify() {
    if (!_closed) notifyListeners();
  }

  Future<void> load() async {
    loadError = null;
    _notify();
    try {
      final raw = await read(key);
      trip = raw == null
          ? PackTrip.sample(DateTime.now())
          : PackTrip.read(jsonDecode(raw));
      if (raw == null) save();
    } on Object {
      loadError = 'Your packing list could not be opened.';
    }
    _notify();
  }

  void save() {
    final snapshot = jsonEncode(trip!.toJson());
    _writes = _writes.then((_) async {
      try {
        await write(key, snapshot);
        saveError = null;
      } on Object {
        saveError = 'Changes are in memory. Local save failed.';
      }
      _notify();
    });
    _notify();
  }

  void add(
    Iterable<String> names, {
    String? category,
    int quantity = 1,
    bool? important,
    String? photo,
  }) {
    final t = trip!;
    for (final raw in names) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      final cat = category ?? commonItems[name] ?? 'Essentials';
      final now = DateTime.now();
      t.items.add(
        PackItem(
          id: '${now.microsecondsSinceEpoch}-${_sequence++}',
          name: name,
          category: cat,
          important: important ?? cat == 'Documents',
          quantity: quantity,
          photo: photo,
          updated: now,
          location: placeLabel,
          point: recentPhone,
        ),
      );
    }
    save();
  }

  String get placeLabel {
    final t = trip!;
    if (t.manualPlace.isNotEmpty) return t.manualPlace;
    final fix = recentPhone;
    if (fix != null) {
      final stay = t.stayPoint;
      if (stay != null && distance(fix, stay) <= radiusMeters) return t.stay;
      return 'Phone location';
    }
    return 'Location not recorded';
  }

  static const radiusMeters = 150.0;
  static double distance(PackPoint a, PackPoint b) =>
      Geolocator.distanceBetween(a.lat, a.lng, b.lat, b.lng);
  void status(PackItem i, PackStatus next, {String? holder, DateTime? due}) {
    i.status = next;
    i.updated = DateTime.now();
    i.point = recentPhone;
    i.departed = false;
    i.location = next == PackStatus.atStay ? trip!.stay : placeLabel;
    i.holder = next == PackStatus.handover ? holder : null;
    i.due = next == PackStatus.handover ? due : null;
    save();
  }

  void mode(TravelMode mode) {
    trip!.mode = mode;
    save();
  }

  void manualDeparture() {
    for (final i in trip!.items.where((i) => i.status == PackStatus.inUse)) {
      i.departed = true;
    }
    save();
  }

  void observe(PackPoint p, DateTime time) {
    if (DateTime.now().difference(time) > const Duration(minutes: 5)) return;
    phone = p;
    lastFix = time;
    var changed = false;
    for (final i in trip!.items) {
      if (i.status == PackStatus.inUse &&
          !i.departed &&
          i.point != null &&
          distance(p, i.point!) > radiusMeters) {
        i.departed = true;
        changed = true;
      }
    }
    if (changed) {
      save();
    } else {
      _notify();
    }
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
