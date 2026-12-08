import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/errors/api_failure.dart';
import 'pack_api.dart';
import 'pack_models.dart';
import 'storage_native.dart'
    if (dart.library.js_interop) 'storage_web.dart'
    as disk;

class PackStore extends ChangeNotifier {
  PackStore(
    this.traveler, {
    this.read = disk.readPack,
    this.write = disk.writePack,
    this.api,
  });
  final String traveler;
  final PackApi? api;
  int revision = 0, _edit = 0;
  bool _dirty = false;
  RemotePackList? conflict;
  String? syncMessage;
  Future<void>? _syncing;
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
      final data = raw == null ? null : jsonDecode(raw) as JsonMap;
      trip = data == null
          ? PackTrip.sample(DateTime.now())
          : PackTrip.read(data);
      revision = data?['syncRevision'] as int? ?? 0;
      _dirty = data?['syncPending'] as bool? ?? (data != null);
      if (raw == null) _persist();
      unawaited(sync());
    } on Object {
      loadError = 'Your packing list could not be opened.';
    }
    _notify();
  }

  void save() {
    _edit++;
    _dirty = true;
    _persist();
    unawaited(sync());
  }

  void _persist() {
    final snapshot = jsonEncode({
      ...trip!.toJson(),
      'syncRevision': revision,
      'syncPending': _dirty,
    });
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

  Future<void> sync() {
    if (api == null || trip == null || _closed || conflict != null) {
      return Future.value();
    }
    return _syncing ??= _synchronize().whenComplete(() => _syncing = null);
  }

  Future<void> _synchronize() async {
    try {
      final remote = await api!.fetch();
      if (_closed) return;
      if (!_dirty && remote.trip != null && remote.revision != revision) {
        trip = remote.trip;
        revision = remote.revision;
        _persist();
      } else if (_dirty && remote.revision != revision) {
        // A response can be lost after the server has already committed the write.
        if (jsonEncode(remote.trip?.toJson()) == jsonEncode(trip!.toJson())) {
          _dirty = false;
          revision = remote.revision;
          _persist();
        } else {
          conflict = remote;
          syncMessage = 'Another device changed this list.';
          return;
        }
      }
      while (_dirty && !_closed) {
        final edit = _edit;
        final saved = await api!.put(revision, trip!);
        if (_closed) return;
        revision = saved.revision;
        _dirty = _edit != edit;
        _persist();
      }
      syncMessage = null;
    } on ApiFailure catch (e) {
      if (e.kind == ApiErrorKind.conflict && !_closed) {
        try {
          conflict = await api!.fetch();
        } on Object {
          // A fresh read on retry will detect the conflict.
        }
      }
      syncMessage = conflict != null
          ? 'Another device changed this list.'
          : 'Sync pending. ${e.userMessage}';
    } on Object {
      syncMessage = 'Sync pending. Could not read the server list.';
    } finally {
      _notify();
    }
  }

  Future<void> resolveConflict({required bool keepDevice}) async {
    final other = conflict;
    if (other == null) return;
    conflict = null;
    revision = other.revision;
    if (!keepDevice) trip = other.trip ?? PackTrip.sample(DateTime.now());
    _dirty = keepDevice;
    _persist();
    await sync();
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
