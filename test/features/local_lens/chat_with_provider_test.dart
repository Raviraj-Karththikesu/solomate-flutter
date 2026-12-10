import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/local_lens/domain/local_lens_models.dart';
import 'package:solomate_flutter/features/local_lens/infrastructure/local_lens_api_repository.dart';
import 'package:solomate_flutter/features/local_lens/presentation/local_lens_view.dart';

const _listing = LocalLensListing(
  id: 'listing-1',
  title: 'Kandy Tuk Tuk Tour',
  description: 'Half-day city tour.',
  listingType: 'Tour',
  categoryName: 'Tours',
  categorySlug: 'tours',
  businessName: 'Hill Country Tuk Tours',
  locationLabel: 'Kandy',
  priceMin: 2000,
  priceMax: 5000,
  currencyCode: 'LKR',
);

const _started = ProviderChatStart(
  connectionId: 'conn-1',
  chatUserId: 'chat-user-1',
  displayName: 'Hill Country Tuk Tours',
);

final class _Transport implements ApiTransport {
  _Transport(this.response);

  final ApiResponse response;
  final requests = <ApiRequest>[];

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    requests.add(request);
    return response;
  }
}

Widget _host(LocalLensDetailScreen screen) => MaterialApp(home: screen);

void main() {
  group('LocalLensApiRepository.startChat', () {
    test('posts to the listing chat endpoint and reads the conversation', () async {
      final transport = _Transport(const ApiResponse(
        statusCode: 200,
        body: '{"connectionId":"conn-1","chatUserId":"chat-user-1",'
            '"displayName":"Hill Country Tuk Tours"}',
      ));
      final repo = LocalLensApiRepository(
        ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport),
      );

      final chat = await repo.startChat('listing-1');

      expect(transport.requests.single.method, ApiMethod.post);
      expect(transport.requests.single.uri.path, '/api/v1/local-lens/listings/listing-1/chat');
      expect(chat.connectionId, 'conn-1');
      expect(chat.chatUserId, 'chat-user-1');
      expect(chat.displayName, 'Hill Country Tuk Tours');
    });

    test('a missing endpoint (older server) is an ApiFailure, not a crash', () async {
      final transport = _Transport(const ApiResponse(statusCode: 404, body: ''));
      final repo = LocalLensApiRepository(
        ApiClient(config: ApiConfig('https://localhost:7120'), transport: transport),
      );

      await expectLater(repo.startChat('listing-1'), throwsA(isA<ApiFailure>()));
    });
  });

  group('Chat with provider button', () {
    testWidgets('opens the chat with a pre-filled question about the service', (tester) async {
      String? startedFor;
      ProviderChatStart? opened;
      String? draft;

      await tester.pumpWidget(_host(LocalLensDetailScreen(
        listing: _listing,
        startChat: (id) async {
          startedFor = id;
          return _started;
        },
        openChat: (context, chat, text) async {
          opened = chat;
          draft = text;
        },
      )));

      await tester.scrollUntilVisible(find.byKey(const Key('lens_chat_button')), 200);
      expect(find.text('Chat with provider'), findsOneWidget);
      await tester.tap(find.byKey(const Key('lens_chat_button')));
      await tester.pumpAndSettle();

      expect(startedFor, 'listing-1');
      expect(opened?.connectionId, 'conn-1');
      expect(draft, contains('Kandy Tuk Tuk Tour'));
    });

    testWidgets('a refused chat shows a message and keeps the screen usable', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_host(LocalLensDetailScreen(
        listing: _listing,
        startChat: (id) async {
          calls++;
          throw const ApiFailure(ApiErrorKind.notFound, statusCode: 404);
        },
        openChat: (context, chat, text) async => fail('must not open'),
      )));

      await tester.scrollUntilVisible(find.byKey(const Key('lens_chat_button')), 200);
      await tester.tap(find.byKey(const Key('lens_chat_button')));
      await tester.pumpAndSettle();

      expect(find.text('This service is no longer available for chat.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // The button works again after the failure.
      await tester.tap(find.byKey(const Key('lens_chat_button')));
      await tester.pumpAndSettle();
      expect(calls, 2);
    });

    testWidgets('an unexpected error never crashes the screen', (tester) async {
      await tester.pumpWidget(_host(LocalLensDetailScreen(
        listing: _listing,
        startChat: (id) async => throw StateError('boom'),
      )));

      await tester.scrollUntilVisible(find.byKey(const Key('lens_chat_button')), 200);
      await tester.tap(find.byKey(const Key('lens_chat_button')));
      await tester.pumpAndSettle();

      expect(find.text('Chat is not available right now. Please try again.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without a signed-in app scope the button is not offered', (tester) async {
      await tester.pumpWidget(_host(const LocalLensDetailScreen(listing: _listing)));

      expect(find.byKey(const Key('lens_chat_button')), findsNothing);
      expect(find.byKey(const Key('lens_detail_note')), findsOneWidget);
    });
  });
}
