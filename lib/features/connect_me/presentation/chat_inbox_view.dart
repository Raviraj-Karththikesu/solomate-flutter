import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import '../../../shared/widgets/profile_photo_avatar.dart';

import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../domain/connect_models.dart';
import '../infrastructure/connect_me_api_repository.dart';
import 'chat_screen.dart';
import '../../../core/theme/solo_colors.dart';

/// CM-J09, CM-J10: the messages inbox with All / Unread / Archived filters and
/// long-press actions (pin, mute, archive, mark unread, clear, delete).
final class ChatInboxView extends StatefulWidget {
  const ChatInboxView({
    super.key,
    required this.repository,
    required this.myUserId,
  });

  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  State<ChatInboxView> createState() => _ChatInboxViewState();
}

enum _InboxFilter { all, unread, archived }

final class _ChatInboxViewState extends State<ChatInboxView> {
  late final Loadable<List<ChatConversation>> _active = Loadable(
    () => widget.repository.inbox(),
  );
  late final Loadable<List<ChatConversation>> _archived = Loadable(
    () => widget.repository.inbox(archived: true),
  );
  _InboxFilter _filter = _InboxFilter.all;
  String _search = '';
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && _active.hasData && !_active.isLoading) _active.load();
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _active.dispose();
    _archived.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    await Future.wait([_active.load(), _archived.load()]);
  }

  Future<void> _open(ChatConversation chat) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          connectionId: chat.connectionId,
          travelerId: chat.travelerId,
          title: chat.fullName,
          repository: widget.repository,
          myUserId: widget.myUserId,
        ),
      ),
    );
    if (mounted) await _reload();
  }

  Future<void> _menu(ChatConversation chat) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                chat.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
              ),
              title: Text(chat.isPinned ? 'Unpin' : 'Pin'),
              onTap: () => Navigator.pop(sheetContext, 'pin'),
            ),
            ListTile(
              leading: Icon(
                chat.isMuted
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
              ),
              title: Text(chat.isMuted ? 'Unmute' : 'Mute'),
              onTap: () => Navigator.pop(sheetContext, 'mute'),
            ),
            ListTile(
              leading: Icon(
                chat.isArchived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
              ),
              title: Text(chat.isArchived ? 'Unarchive' : 'Archive'),
              onTap: () => Navigator.pop(sheetContext, 'archive'),
            ),
            ListTile(
              leading: const Icon(Icons.mark_chat_unread_outlined),
              title: const AppText('Mark as unread'),
              onTap: () => Navigator.pop(sheetContext, 'unread'),
            ),
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: const AppText('Clear chat'),
              onTap: () => Navigator.pop(sheetContext, 'clear'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const AppText('Delete chat'),
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
          ],
        ),
      ),
    );

    if (choice == null || !mounted) return;

    try {
      final repository = widget.repository;

      switch (choice) {
        case 'pin':
          await repository.setPreferences(chat, pinned: !chat.isPinned);
        case 'mute':
          await repository.setPreferences(chat, muted: !chat.isMuted);
        case 'archive':
          await repository.setPreferences(chat, archived: !chat.isArchived);
        case 'unread':
          await repository.setPreferences(chat, markedUnread: true);
        case 'clear':
          if (await _confirm(
            'Clear this chat?',
            'Messages are hidden for you only.',
          )) {
            await repository.clearChat(chat);
          }
        case 'delete':
          if (await _confirm(
            'Delete this chat?',
            'The chat is removed from your list until a new message arrives.',
          )) {
            await repository.deleteChat(chat);
          }
      }

      if (mounted) await _reload();
    } on Object catch (error) {
      if (mounted) {
        SoloNotice.of(
          context,
        ).show(NoticeMessage(kind: NoticeKind.error, content: Text(failureOf(error).userMessage)));
      }
    }
  }

  Future<bool> _confirm(String title, String body) async {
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

  @override
  Widget build(BuildContext context) {
    final source = _filter == _InboxFilter.archived ? _archived : _active;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            SoloDimensions.screenPadding,
            SoloSpacing.sm,
            SoloDimensions.screenPadding,
            0,
          ),
          child: TextField(
            decoration: const InputDecoration(
              hint: AppText('Search conversations'),
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) =>
                setState(() => _search = value.trim().toLowerCase()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SoloDimensions.screenPadding,
            vertical: SoloSpacing.sm,
          ),
          child: SegmentedButton<_InboxFilter>(
            segments: const [
              ButtonSegment(value: _InboxFilter.all, label: AppText('All')),
              ButtonSegment(value: _InboxFilter.unread, label: AppText('Unread')),
              ButtonSegment(
                value: _InboxFilter.archived,
                label: AppText('Archived'),
              ),
            ],
            selected: {_filter},
            onSelectionChanged: (value) =>
                setState(() => _filter = value.first),
          ),
        ),
        Expanded(
          child: LoadableView<List<ChatConversation>>(
            key: ValueKey(_filter == _InboxFilter.archived),
            source: source,
            loadingMessage: 'Loading messages...',
            isEmpty: (items) => _visible(items).isEmpty,
            emptyTitle: _filter == _InboxFilter.unread
                ? 'No unread chats'
                : 'No conversations yet',
            emptyMessage: 'Chats start after a connection request is accepted.',
            builder: (context, items) {
              final chats = _visible(items);

              return ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(SoloDimensions.screenPadding),
                itemCount: chats.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: SoloSpacing.xs),
                itemBuilder: (context, index) => _tile(chats[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  List<ChatConversation> _visible(List<ChatConversation> items) {
    final filtered = items.where((chat) {
      if (_search.isNotEmpty &&
          !chat.fullName.toLowerCase().contains(_search)) {
        return false;
      }
      if (_filter == _InboxFilter.unread) {
        return chat.unreadCount > 0 || chat.markedUnread;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return (b.lastMessageAt ?? DateTime(2000)).compareTo(
        a.lastMessageAt ?? DateTime(2000),
      );
    });

    return filtered;
  }

  Widget _tile(ChatConversation chat) {
    final unread = chat.unreadCount > 0 || chat.markedUnread;

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => _open(chat),
        onLongPress: () => _menu(chat),
        leading: ProfilePhotoAvatar(
          travelerId: chat.travelerId,
          radius: 20,
          backgroundColor: SoloColors.surfaceMuted,
          child: Text(
            chat.fullName.isEmpty
                ? '?'
                : chat.fullName.substring(0, 1).toUpperCase(),
            style: TextStyle(color: SoloColors.brand),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                chat.fullName,
                style: TextStyle(
                  fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
            if (chat.isPinned) const Icon(Icons.push_pin, size: 14),
            if (chat.isMuted) const Icon(Icons.notifications_off, size: 14),
          ],
        ),
        subtitle: Text(
          chat.isBlocked ? 'Blocked' : (chat.lastMessage ?? 'No messages yet'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: unread
            ? CircleAvatar(
                radius: 11,
                backgroundColor: SoloPalette.emerald,
                child: Text(
                  chat.unreadCount > 0 ? '${chat.unreadCount}' : '',
                  style: const TextStyle(fontSize: 11, color: Colors.white),
                ),
              )
            : null,
      ),
    );
  }
}

/// The Messages screen opened from the Home header.
final class ChatInboxScreen extends StatelessWidget {
  const ChatInboxScreen({
    super.key,
    required this.repository,
    required this.myUserId,
  });

  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('Messages')),
      body: SafeArea(
        child: ChatInboxView(repository: repository, myUserId: myUserId),
      ),
    );
  }
}
