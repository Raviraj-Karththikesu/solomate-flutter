import 'package:flutter/material.dart';

import 'connect_me_controller.dart';
import 'views/chat_conversation_screen.dart';
import 'views/messages_screen.dart';
import 'views/request_received_screen.dart';
import 'views/request_sent_screen.dart';
import 'views/traveler_details_screen.dart';

/// Messages, My Connections and Requests on live data. Every list comes from
/// the backend through [ConnectMeController]; accepting, declining, cancelling
/// and opening a chat are real actions.
final class ConnectMeMessagesPage extends StatelessWidget {
  const ConnectMeMessagesPage({super.key});

  static String _time(DateTime? at) {
    if (at == null) return '';
    final local = at.toLocal();
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final day = DateUtils.dateOnly(local);

    if (day == today) {
      final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final minute = local.minute.toString().padLeft(2, '0');

      return '$hour:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
    }
    if (today.difference(day).inDays == 1) return 'Yesterday';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${local.day} ${months[local.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final live = ConnectMeScope.maybeOf(context);
    if (live == null) return const MessagesScreen();

    return ListenableBuilder(
      listenable: live,
      builder: (context, _) => _page(context, live),
    );
  }

  Widget _page(BuildContext context, ConnectMeController live) {
    void say(String message) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    Future<void> run(Future<void> Function() action, String done) async {
      try {
        await action();
        say(done);
      } on Object catch (error) {
        say(ConnectMeController.explain(error));
      }
    }

    MessageChatItem item(
      String id,
      String name,
      String line, {
      String time = '',
      int unread = 0,
      bool muted = false,
    }) {
      final card = live.cardFor(id, name);

      return MessageChatItem(
        id: id,
        name: name,
        photo: card.photoUrl ?? '',
        lastMessage: line,
        time: time,
        unreadCount: unread,
        isVerified: card.isVerified,
        isMuted: muted,
        subtitle: card.subtitle,
        interests: card.interests,
      );
    }

    void openChat(MessageChatItem person) {
      final id = person.id;
      if (id == null) return;
      Navigator.of(context).push<void>(
        connectMeRoute<void>(
          context,
          (_) =>
              ChatConversationScreen(traveler: live.cardFor(id, person.name)),
        ),
      );
    }

    void openProfile(MessageChatItem person) {
      final id = person.id;
      if (id == null) return;
      Navigator.of(context).push<void>(
        connectMeRoute<void>(
          context,
          (_) => TravelerDetailsScreen(
            traveler: live.cardFor(id, person.name),
            isConnected: live.relationOf(id) == TravelerRelation.connected,
          ),
        ),
      );
    }

    return MessagesScreen(
      chats: [
        for (final c in live.chats)
          item(
            c.travelerId,
            c.fullName,
            c.lastMessage ?? 'No messages yet',
            time: _time(c.lastMessageAt),
            unread: c.unreadCount,
            muted: c.isMuted,
          ),
      ],
      connections: [
        for (final c in live.connections)
          item(c.travelerId, c.fullName, 'Connected ${_time(c.connectedAt)}'),
      ],
      requests: [
        for (final r in live.receivedRequests)
          item(
            r.senderId,
            r.senderName,
            'Wants to connect',
            time: _time(r.createdAt),
          ),
      ],
      sentRequests: [
        for (final r in live.sentRequests)
          item(
            r.recipientId,
            r.recipientName,
            'Request sent',
            time: _time(r.createdAt),
          ),
      ],
      onOpenChat: openChat,
      onOpenProfile: openProfile,
      onOpenReceived: (person) {
        final id = person.id;
        if (id == null) return;
        Navigator.of(context).push<bool>(
          connectMeRoute<bool>(
            context,
            (_) =>
                RequestReceivedScreen(traveler: live.cardFor(id, person.name)),
          ),
        );
      },
      onOpenSent: (person) async {
        final id = person.id;
        if (id == null) return;
        final cancelled = await Navigator.of(context).push<bool>(
          connectMeRoute<bool>(
            context,
            (_) => RequestSentScreen(traveler: live.cardFor(id, person.name)),
          ),
        );
        if (cancelled == true) {
          await run(
            () => live.cancelRequestTo(id),
            'Connection request cancelled',
          );
        }
      },
      onAcceptRequest: (person) {
        final id = person.id;
        if (id == null) return;
        run(() => live.accept(id), 'You are now connected with ${person.name}');
      },
      onDeclineRequest: (person) {
        final id = person.id;
        if (id == null) return;
        run(() => live.decline(id), 'Request declined');
      },
      onCancelRequest: (person) {
        final id = person.id;
        if (id == null) return;
        run(() => live.cancelRequestTo(id), 'Connection request cancelled');
      },
    );
  }
}
