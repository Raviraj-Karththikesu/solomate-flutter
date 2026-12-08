import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/features/pack_checker/pack_api.dart';
import 'package:solomate_flutter/features/pack_checker/pack_models.dart';
import 'package:solomate_flutter/features/pack_checker/pack_store.dart';

class _Remote extends PackApi {
  _Remote() : super(ApiClient(), () => true);
  RemotePackList state = const RemotePackList(0, null);
  bool loseResponse = false;
  Completer<void>? delayNextPut;
  final started = Completer<void>();
  @override
  Future<RemotePackList> fetch() async => state;
  @override
  Future<RemotePackList> put(int revision, PackTrip trip) async {
    final copy = PackTrip.read(jsonDecode(jsonEncode(trip.toJson())));
    final delay = delayNextPut;
    if (delay != null) {
      delayNextPut = null;
      started.complete();
      await delay.future;
    }
    if (revision != state.revision)
      throw const ApiFailure(ApiErrorKind.conflict);
    state = RemotePackList(revision + 1, copy);
    if (loseResponse) {
      loseResponse = false;
      throw const ApiFailure(ApiErrorKind.transport);
    }
    return state;
  }
}

void main() {
  late _Remote server;
  late Map<String, String> disk;
  PackStore open() => PackStore(
    'one',
    api: server,
    read: (k) async => disk[k],
    write: (k, v) async {
      disk[k] = v;
    },
  );
  setUp(() {
    server = _Remote();
    disk = {};
  });
  test(
    'lost acknowledgement after PUT recovers on restart without another write',
    () async {
      final a = open();
      await a.load();
      await a.sync();
      server.loseResponse = true;
      a.add(['Notebook']);
      await a.sync();
      await a.flushed;
      expect(a.syncMessage, isNotNull);
      a.dispose();
      final b = open();
      await b.load();
      await b.sync();
      expect(b.conflict, isNull);
      expect(b.revision, 1);
      expect(server.state.revision, 1);
      expect(b.trip!.items.last.name, 'Notebook');
      await b.flushed;
      b.dispose();
    },
  );
  test(
    'edits made while a write is in flight are saved in a subsequent revision',
    () async {
      final a = open();
      await a.load();
      await a.sync();
      final gate = Completer<void>();
      server.delayNextPut = gate;
      a.add(['Notebook']);
      await server.started.future;
      a.add(['Torch']);
      gate.complete();
      await a.sync();
      expect(a.revision, 2);
      expect(server.state.trip!.items.last.name, 'Torch');
      await a.flushed;
      a.dispose();
    },
  );
  test('legacy local list conflicts with a different server list until device is chosen', () async {
    final a = open();
    final local = PackTrip.sample(DateTime(2026));
    local.stay = 'Local stay';
    disk[a.key] = jsonEncode(local.toJson());
    server.state = RemotePackList(7, PackTrip.sample(DateTime(2026)));
    await a.load();
    await a.sync();
    expect(a.conflict, isNotNull);
    expect(a.trip!.stay, 'Local stay');
    await a.resolveConflict(keepDevice: true);
    expect(server.state.trip!.stay, 'Local stay');
    expect(a.revision, 8);
    await a.flushed;
    a.dispose();
  });
}
