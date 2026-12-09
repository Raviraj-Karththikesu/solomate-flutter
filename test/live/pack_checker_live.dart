// Launched by the backend's SoloMate.PackChecker.Tests --flutter fixture.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';
import 'package:solomate_flutter/core/auth/session_models.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/core/network/http_api_transport.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/shared/services/solo_services.dart';
import 'package:solomate_flutter/features/pack_checker/pack_api.dart';
import 'package:solomate_flutter/features/pack_checker/pack_checker_screen.dart';
import 'package:solomate_flutter/features/pack_checker/pack_store.dart';

class _TestNetwork implements ApiTransport {
  _TestNetwork(this.transport);
  final ApiTransport transport;
  bool online = true;
  @override
  Future<ApiResponse> send(ApiRequest request) {
    if (!online) throw const ApiFailure(ApiErrorKind.transport);
    return transport.send(request);
  }
}

void main() {
  final env = Platform.environment;
  final config = ApiConfig(env['PACK_TEST_ORIGIN']!);
  if (config.origin.host != '127.0.0.1') {
    throw StateError('Expected a loopback fixture');
  }
  final trust = SecurityContext()
    ..setTrustedCertificatesBytes(utf8.encode(env['PACK_TEST_CERT']!));
  final io = HttpClient(context: trust);
  LiveTestWidgetsFlutterBinding();
  testWidgets(
    'Flutter checklist syncs to SQL through the signed-in traveler API',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final transport = HttpApiTransport.forTesting(config, IOClient(io));
      addTearDown(transport.close);
      final network = _TestNetwork(transport);
      final services = SoloServices.forTesting(config, network);
      addTearDown(services.dispose);
      final session = services.session,
          id = env['PACK_TEST_TRAVELER']!,
          now = DateTime.now().toUtc();
      expect(
        session.acceptAuthentication(
          session.beginAuthentication(),
          SessionGrant(
            identity: TravelerIdentity(
              userId: id,
              fullName: 'Fixture Traveler',
              email: 'pack@example.invalid',
              role: SoloRoles.traveler,
              isEmailVerified: true,
            ),
            accessToken: env['PACK_TEST_TOKEN']!,
            refreshToken: 'unused-test-refresh',
            accessTokenExpiresAt: now.add(const Duration(minutes: 5)),
            refreshTokenExpiresAt: now.add(const Duration(hours: 1)),
          ),
        ),
        isTrue,
      );
      final api = PackApi(
        services.protectedApi,
        () => session.identity?.userId == id,
      );
      final disk = <String, String>{};
      PackStore open(Map<String, String> cache) => PackStore(
        id,
        api: api,
        read: (k) async => cache[k],
        write: (k, v) async {
          cache[k] = v;
        },
      );
      final store = open(disk);
      addTearDown(store.dispose);
      await store.load();
      await store.sync();
      expect(store.syncMessage, isNull);
      await tester.pumpWidget(
        MaterialApp(
          home: PackCheckerScreen(traveler: id, store: store),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label).first;
        await Scrollable.ensureVisible(tester.element(f), alignment: 0.45);
        await tester.pumpAndSettle();
        expect(f.hitTestable(), findsOneWidget);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('Add Item');
      await tap('Camera');
      await store.sync();
      expect((await api.fetch()).trip!.items.last.name, 'Camera');
      await tap('Trip Mode');
      await tap('Going Out');
      await tap('Alerts');
      expect(find.text('Going out?'), findsOneWidget);
      await store.sync();
      final summary = await services.protectedApi.request(
        ApiMethod.get,
        PackApi.path,
      ) as Map;
      expect(summary['summary']['warningItemIds'], isEmpty);
      expect(summary['summary']['returnReminders'], hasLength(1));
      await tap('Start checkout review');
      expect(find.text('Attention!'), findsOneWidget);
      while (store.trip!.items.any((i) => !i.status.resolved)) {
        await tap('Mark as collected');
      }
      await store.sync();
      expect(find.text('All Set!'), findsOneWidget);
      expect((await api.fetch()).trip!.allSet, isTrue);

      await tap('Continue My Journey');
      network.online = false;
      await tap('Add Item');
      await tap('Headphones');
      await store.sync();
      await store.flushed;
      expect(store.syncMessage, isNotNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      network.online = true;
      final reopened = open(disk);
      addTearDown(reopened.dispose);
      await reopened.load();
      await reopened.sync();
      expect((await api.fetch()).trip!.items.last.name, 'Headphones');
      final second = open({});
      addTearDown(second.dispose);
      await second.load();
      await second.sync();
      expect(second.trip!.items.last.name, 'Headphones');
      reopened.add(['Notebook']);
      await reopened.sync();
      second.add(['Torch']);
      await second.sync();
      expect(second.conflict, isNotNull);
      await second.resolveConflict(keepDevice: false);
      expect(second.trip!.items.last.name, 'Notebook');
      expect(second.syncMessage, isNull);
    },
  );
}
