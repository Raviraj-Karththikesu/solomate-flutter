import 'package:flutter/material.dart';

import 'views/messages_screen.dart';
import 'views/request_received_screen.dart';
import 'views/request_sent_screen.dart';
import 'views/request_confirmed_screen.dart';
import 'views/traveler_details_screen.dart';
import 'views/chat_conversation_screen.dart';
import 'widgets/traveler_card.dart';

// Temporary local preview only.
void main() {
  final travelers = <TravelerCardData>[
    TravelerCardData(
      name: 'Tharushi Silva',
      tripMatchPercentage: 92,
      biography: 'I love exploring hidden gems, hiking through mountains and capturing beautiful moments along the way.',
      tripLabel: 'Ella Trip - 14-16 Nov',
      rating: 4.8,
      reviewCount: 124,
      photoUrl: 'assets/images/connect_me/travelers/tharushi.png',
      subtitle: 'Sri Lanka | Solo Traveler',
      interests: ['Hiking', 'Photography', 'Mountains'],
      isVerified: true,
    ),
    TravelerCardData(
      name: 'Nimal Perera',
      tripMatchPercentage: 85,
      biography: 'I enjoy discovering Sri Lanka\'s cultural heritage, peaceful landscapes and beautiful natural destinations.',
      tripLabel: 'Kandy Trip - 20-22 Nov',
      rating: 4.7,
      reviewCount: 98,
      photoUrl: 'assets/images/connect_me/travelers/nimal.png',
      subtitle: 'Sri Lanka | Solo Traveler',
      interests: ['Culture', 'Photography', 'Nature'],
      isVerified: true,
    ),
    TravelerCardData(
      name: 'Aanya Roy',
      tripMatchPercentage: 78,
      biography: 'I love coastal adventures, local food and capturing unforgettable travel memories.',
      tripLabel: 'Galle Trip - 18-20 Nov',
      rating: 4.9,
      reviewCount: 210,
      photoUrl: 'assets/images/connect_me/travelers/aanya.png',
      subtitle: 'India | Solo Traveler',
      interests: ['Photography', 'Beach', 'Food'],
      isVerified: true,
    ),
    TravelerCardData(
      name: 'Rasath Ahmed',
      tripMatchPercentage: 88,
      biography: 'I enjoy cycling, exploring nature and discovering new places with fellow travelers.',
      tripLabel: 'Jaffna Trip - 21-24 Nov',
      rating: 4.6,
      reviewCount: 76,
      photoUrl: 'assets/images/connect_me/travelers/rasath.png',
      subtitle: 'Sri Lanka | Solo Traveler',
      interests: ['Cycling', 'Photography', 'Nature'],
      isVerified: true,
    ),
  ];

  const messages = {
    'tharushi': 'Shall we plan our next trip?',
    'nimal': 'Thank you!',
    'aanya': 'See you in Galle.',
    'rasath': 'The itinerary looks good.',
  };

  const times = {
    'tharushi': '6:51 PM',
    'nimal': '4:20 PM',
    'aanya': 'Yesterday',
    'rasath': '28 Nov',
  };

  final chats = travelers.map((traveler) {
    final key = traveler.name.split(' ').first.toLowerCase();

    return MessageChatItem(
      name: traveler.name,
      subtitle: traveler.subtitle,
      interests: traveler.interests,
      photo: traveler.photoUrl ?? '',
      lastMessage: messages[key] ?? '',
      time: times[key] ?? '',
      unreadCount: key == 'tharushi' ? 2 : 0,
      isVerified: traveler.isVerified,
      isMuted: key == 'aanya',
    );
  }).toList();

  // Isolated request fixtures for visual and interaction testing.
  const requestTravelers = <TravelerCardData>[
    TravelerCardData(
      name: 'Kavindu Perera',
      subtitle: 'Sri Lanka | Solo Traveler',
      interests: ['Hiking', 'Photography'],
    ),
    TravelerCardData(
      name: 'Dilini Fernando',
      subtitle: 'Sri Lanka | Solo Traveler',
      interests: ['Nature', 'Culture'],
    ),
    TravelerCardData(
      name: 'Preview Traveler',
      subtitle: 'Solo Traveler',
      interests: ['Adventure'],
    ),
  ];

  travelers.addAll(requestTravelers);

  MessageChatItem requestItem(TravelerCardData traveler) {
    return MessageChatItem(
      name: traveler.name,
      subtitle: traveler.subtitle,
      interests: traveler.interests,
      photo: traveler.photoUrl ?? '',
      lastMessage: '',
      time: '',
      isVerified: traveler.isVerified,
    );
  }

  final connections = <MessageChatItem>[...chats];

  final received = requestTravelers.take(2).map(requestItem).toList();

  final sent = requestTravelers.skip(2).map(requestItem).toList();

  TravelerCardData travelerFor(MessageChatItem person) {
    return travelers.firstWhere((item) => item.name == person.name);
  }

  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF075C36),
      ),
      initialRoute: '/messages',
      routes: {
        '/': (context) => Scaffold(
          appBar: AppBar(title: const Text('Home')),
          body: Center(
            child: FilledButton.icon(
              onPressed: () {
                Navigator.pushNamed(context, '/messages');
              },
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('Message'),
            ),
          ),
        ),
        '/messages': (_) => StatefulBuilder(
          builder: (context, refresh) {
            void resolveReceived(MessageChatItem person, bool accepted) {
              refresh(() {
                if (!received.remove(person)) return;

                if (accepted && !connections.contains(person)) {
                  connections.add(person);
                }
              });
            }

            Future<bool> confirm(String title, String action) async {
              return await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(title),
                      actions: [
                        TextButton(
                          onPressed: () {
                            Navigator.pop(dialogContext, false);
                          },
                          child: const Text(
                            'Back',
                            style: TextStyle(color: Colors.black),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(dialogContext, true);
                          },
                          child: Text(
                            action,
                            style: const TextStyle(color: Color(0xFFD32F2F)),
                          ),
                        ),
                      ],
                    ),
                  ) ??
                  false;
            }

            return MessagesScreen(
              chats: chats,
              connections: connections,
              requests: received,
              sentRequests: sent,

              onOpenProfile: (person) {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => TravelerDetailsScreen(
                      traveler: travelerFor(person),
                      isConnected: true,
                    ),
                  ),
                );
              },

              onOpenChat: (person) {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ChatConversationScreen(traveler: travelerFor(person)),
                  ),
                );
              },

              onOpenReceived: (person) async {
                final result = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute<bool>(
                    builder: (_) =>
                        RequestReceivedScreen(traveler: travelerFor(person)),
                  ),
                );

                if (!context.mounted || result == null) return;

                resolveReceived(person, result);
              },

              onAcceptRequest: (person) {
                resolveReceived(person, true);

                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        RequestConfirmedScreen(traveler: travelerFor(person)),
                  ),
                );
              },

              onDeclineRequest: (person) async {
                final approved = await confirm(
                  'Decline this request?',
                  'Decline',
                );

                if (!context.mounted || !approved) return;

                resolveReceived(person, false);
              },

              onOpenSent: (person) async {
                final cancelled = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute<bool>(
                    builder: (_) =>
                        RequestSentScreen(traveler: travelerFor(person)),
                  ),
                );

                if (!context.mounted || cancelled != true) return;

                refresh(() => sent.remove(person));
              },

              onCancelRequest: (person) async {
                final approved = await confirm(
                  'Cancel this request?',
                  'Cancel Request',
                );

                if (!context.mounted || !approved) return;

                refresh(() => sent.remove(person));
              },
            );
          },
        ),
      },
    ),
  );
}
