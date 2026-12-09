import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/connect_me/presentation/connect_me_messages_page.dart';
import 'package:solomate_flutter/features/connect_me/presentation/views/chat_conversation_screen.dart';
import 'package:solomate_flutter/features/connect_me/presentation/views/explore_travelers_screen.dart';
import 'package:solomate_flutter/features/connect_me/presentation/widgets/traveler_card.dart';

void main() {
  const fixture = TravelerCardData(
    name: 'Preview Fixture',
    subtitle: 'Preview only',
    interests: [],
  );

  testWidgets('live discovery cannot display preview fixtures', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: ExploreTravelersScreen(
        requireLive: true,
        previewTravelers: [fixture],
      ),
    ));
    expect(find.text('Traveler discovery is unavailable.'), findsOneWidget);
    expect(find.text('Preview Fixture'), findsNothing);
  });

  testWidgets('live messages without controller show unavailable state', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ConnectMeMessagesPage()));
    expect(find.text('Messaging service is unavailable.'), findsOneWidget);
  });

  testWidgets('real traveler chat without controller cannot send preview text', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(
      home: ChatConversationScreen(traveler: TravelerCardData(
        id: 'real-traveler',
        name: 'Real Traveler',
        subtitle: 'Solo Traveler',
        interests: [],
      )),
    ));
    expect(find.text('Chat is unavailable until you are connected.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
