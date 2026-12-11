import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import '../../../shared/widgets/profile_photo_avatar.dart';

import '../domain/connect_models.dart';
import 'connect_me_controller.dart';
import 'views/chat_conversation_screen.dart';
import 'views/messages_screen.dart';
import 'views/request_received_screen.dart';
import 'views/request_sent_screen.dart';
import 'views/traveler_details_screen.dart';
import '../../../core/theme/solo_colors.dart';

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
    if (live == null) {
      return Scaffold(
        appBar: AppBar(title: const AppText('Messages')),
        body: const Center(child: AppText('Messaging service is unavailable.')),
      );
    }

    return ListenableBuilder(
      listenable: live,
      builder: (context, _) => _page(context, live),
    );
  }

  Widget _page(BuildContext context, ConnectMeController live) {
    void say(String message) {
      if (!context.mounted) return;
      SoloNotice.of(context)
        ..hide()
        ..show(NoticeMessage(content: Text(message)));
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
      bool pinned = false,
      bool archived = false,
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
        isPinned: pinned,
        isArchived: archived,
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
            pinned: c.isPinned,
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
      onOpenArchived: () => Navigator.of(context).push<void>(
        connectMeRoute<void>(context, (_) => const ConnectMeArchivedPage()),
      ),
      onOpenBlocked: () => Navigator.of(context).push<void>(
        connectMeRoute<void>(context, (_) => const ConnectMeBlockedPage()),
      ),
      onChatAction: (action, items) async {
        final chats = <ChatConversation>[
          for (final item in items)
            if (item.id != null) ?live.chatFor(item.id!),
        ];
        if (chats.isEmpty) return;

        if (action == 'clear' || action == 'delete') {
          final ok = await _confirm(
            context,
            action == 'clear' ? 'Clear chat?' : 'Remove chat?',
            action == 'clear' ? 'Messages are hidden for you only.' : 'The chat is removed from your list until a new message arrives.',
          );
          if (!ok) return;
        }

        try {
          switch (action) {
            case 'pin':
              final pin = !chats.every((c) => c.isPinned);
              for (final c in chats) {
                await live.setPinned(c, pin);
              }
              say(pin ? 'Pinned' : 'Unpinned');
            case 'mute':
              final mute = !chats.every((c) => c.isMuted);
              for (final c in chats) {
                await live.setMuted(c, mute);
              }
              say(mute ? 'Muted' : 'Unmuted');
            case 'archive':
              for (final c in chats) {
                await live.setArchived(c, true);
              }
              say('Archived. Find it under Archived chats in the menu.');
            case 'unread':
              for (final c in chats) {
                await live.markUnread(c);
              }
              say('Marked as unread');
            case 'clear':
              for (final c in chats) {
                await live.clearChat(c);
              }
              say('Chat cleared for you');
            case 'delete':
              for (final c in chats) {
                await live.deleteChat(c);
              }
              say('Chat removed');
          }
        } on Object catch (error) {
          say(ConnectMeController.explain(error));
        }
      },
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

Future<bool> _confirm(BuildContext context, String title, String body) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const AppText('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const AppText('Confirm'),
        ),
      ],
    ),
  );

  return result == true;
}

Color get _forest => SoloColors.brand;
Color get _cream => SoloColors.background;

Widget _empty(IconData icon, String title, String message) => Center(
  child: Padding(
    padding: const EdgeInsets.all(28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 54, color: _forest),
        const SizedBox(height: 16),
        Text(
          title,
          style: TextStyle(
            color: _forest,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
      ],
    ),
  ),
);

void _fail(BuildContext context, Object error) {
  if (!context.mounted) return;
  SoloNotice.of(
    context,
  ).show(NoticeMessage(kind: NoticeKind.error, content: Text(ConnectMeController.explain(error))));
}

/// Chats the traveler archived; they can be opened or moved back to Chats.
final class ConnectMeArchivedPage extends StatelessWidget {
  const ConnectMeArchivedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final live = ConnectMeScope.maybeOf(context);

    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        title: const AppText('Archived chats'),
        backgroundColor: _cream,
        foregroundColor: _forest,
      ),
      body: live == null
          ? const SizedBox.shrink()
          : ListenableBuilder(
              listenable: live,
              builder: (context, _) {
                final chats = live.archivedChats;
                if (chats.isEmpty) {
                  return _empty(
                    Icons.archive_outlined,
                    'No archived chats',
                    'Chats you archive appear here.',
                  );
                }

                return ListView.separated(
                  itemCount: chats.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final chat = chats[index];

                    return ListTile(
                      key: Key('archived_${chat.travelerId}'),
                      leading: ProfilePhotoAvatar(
                        travelerId: chat.travelerId,
                        radius: 20,
                        backgroundColor: const Color(0xFFE5EDE1),
                        child: Icon(Icons.person, color: _forest),
                      ),
                      title: Text(chat.fullName),
                      subtitle: Text(
                        chat.lastMessage ?? 'No messages yet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        key: Key('unarchive_${chat.travelerId}'),
                        tooltip: 'Move back to Chats',
                        icon: const Icon(Icons.unarchive_outlined),
                        onPressed: () async {
                          try {
                            await live.setArchived(chat, false);
                          } on Object catch (error) {
                            if (context.mounted) _fail(context, error);
                          }
                        },
                      ),
                      onTap: () => Navigator.of(context).push<void>(
                        connectMeRoute<void>(
                          context,
                          (_) => ChatConversationScreen(
                            traveler: live.cardFor(
                              chat.travelerId,
                              chat.fullName,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

/// Travelers the signed-in traveler blocked, with a way to unblock them.
final class ConnectMeBlockedPage extends StatelessWidget {
  const ConnectMeBlockedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final live = ConnectMeScope.maybeOf(context);

    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        title: const AppText('Blocked travelers'),
        backgroundColor: _cream,
        foregroundColor: _forest,
      ),
      body: live == null
          ? const SizedBox.shrink()
          : ListenableBuilder(
              listenable: live,
              builder: (context, _) {
                final blocked = live.blocked;
                if (blocked.isEmpty) {
                  return _empty(
                    Icons.block_outlined,
                    'No blocked travelers',
                    'Travelers you block appear here. You can unblock them any time.',
                  );
                }

                return ListView.separated(
                  itemCount: blocked.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final person = blocked[index];

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: SoloColors.surfaceMuted,
                        child: Icon(Icons.person_off_outlined, color: _forest),
                      ),
                      title: Text(person.fullName),
                      trailing: OutlinedButton(
                        key: Key('unblock_${person.travelerId}'),
                        onPressed: () async {
                          final ok = await _confirm(
                            context,
                            'Unblock ${person.fullName}?',
                            'They can find you in Connect Me again.',
                          );
                          if (!ok || !context.mounted) return;
                          try {
                            await live.unblock(person.travelerId);
                          } on Object catch (error) {
                            if (context.mounted) _fail(context, error);
                          }
                        },
                        child: const AppText('Unblock'),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
