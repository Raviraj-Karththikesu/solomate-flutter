import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/widgets/profile_photo_avatar.dart';

import '../../../app/solo_services_scope.dart';
import '../../../core/errors/api_failure.dart';
import '../../../core/realtime/realtime_connection.dart';
import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../domain/connect_models.dart';
import '../infrastructure/connect_me_api_repository.dart';
import '../infrastructure/connect_me_realtime.dart';
import 'traveler_profile_screen.dart';
import '../../../core/theme/solo_colors.dart';

/// CM-J04, CM-J11: a conversation with an accepted connection. Messages are
/// stored first and shown as sent only after the server accepts them. The chat
/// updates the moment the server says the conversation changed (SignalR), with
/// a fallback poll that runs often when the hub is unavailable and rarely when
/// it is live.
final class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.connectionId,
    required this.travelerId,
    required this.title,
    required this.repository,
    required this.myUserId,
    this.initialDraft,
  });

  final String connectionId;
  final String travelerId;
  final String title;
  final ConnectMeApiRepository repository;
  final String myUserId;

  /// Text placed in the message box when the chat opens (the traveler can edit or
  /// delete it before sending), e.g. a question about a Local Lens service.
  final String? initialDraft;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

final class _ChatScreenState extends State<ChatScreen> {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage> _messages = const [];
  ApiFailure? _failure;
  bool _loading = true;
  bool _sending = false;
  ChatMessage? _replyTo;
  ChatMessage? _editing;
  Timer? _poll;
  int _markedThrough = 0;
  ConnectMeRealtime? _live;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    final draft = widget.initialDraft;
    if (draft != null && draft.isNotEmpty) _composer.text = draft;
    _refresh(initial: true);
    // Fallback: every 4 s without the hub, a safety net every 32 s with it.
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      _ticks++;
      final live = _live?.isLive ?? false;
      if (!live || _ticks % 8 == 0) _refresh();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_live != null) return;

    final connection =
        context
            .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
            ?.services
            .realtime ??
        const DisabledRealtimeConnection();
    final live = ConnectMeRealtime(connection);
    _live = live;

    live.start(
      widget.connectionId,
      onRefresh: () {
        if (mounted) _refresh();
      },
    );
  }

  @override
  void dispose() {
    _live?.stop();
    _poll?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool initial = false}) async {
    try {
      final latest = await widget.repository.messages(widget.connectionId);
      if (!mounted) return;
      latest.sort((a, b) => a.sequence.compareTo(b.sequence));
      final changed =
          latest.length != _messages.length ||
          (latest.isNotEmpty &&
              _messages.isNotEmpty &&
              (latest.last.messageId != _messages.last.messageId ||
                  latest.any(
                    (m) => !_messages.any(
                      (o) =>
                          o.messageId == m.messageId && o.version == m.version,
                    ),
                  )));

      if (changed || initial || _failure != null) {
        setState(() {
          _messages = latest;
          _failure = null;
          _loading = false;
        });
        if (initial || changed) _jumpToEnd();
      }
      _markRead(latest);
    } on Object catch (error) {
      if (!mounted) return;
      if (initial || _messages.isEmpty) {
        setState(() {
          _failure = failureOf(error);
          _loading = false;
        });
      }
    }
  }

  void _markRead(List<ChatMessage> messages) {
    final incoming = messages
        .where((m) => m.senderId != widget.myUserId && !m.isDeleted)
        .toList();
    if (incoming.isEmpty) return;
    final through = incoming.last.sequence;

    if (through > _markedThrough) {
      _markedThrough = through;
      widget.repository
          .markRead(widget.connectionId, through)
          .catchError((Object _) {});
    }
  }

  void _jumpToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _explain(Object error) {
    final failure = failureOf(error);

    return switch (failure.kind) {
      ApiErrorKind.forbidden => 'You cannot message this traveler (the connection may have ended or one of you blocked the other).',
      ApiErrorKind.conflict => 'This message could not be changed any more. It may be too old or already changed.',
      _ => failure.userMessage,
    };
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);

    try {
      final editing = _editing;
      if (editing != null) {
        await widget.repository.edit(editing, text);
      } else {
        await widget.repository.sendText(
          connectionId: widget.connectionId,
          text: text,
          replyToMessageId: _replyTo?.messageId,
        );
      }
      if (!mounted) return;
      _composer.clear();
      setState(() {
        _replyTo = null;
        _editing = null;
      });
      await _refresh();
      _jumpToEnd();
    } on Object catch (error) {
      if (mounted) _toast(_explain(error));
    }

    if (mounted) setState(() => _sending = false);
  }

  Future<void> _actions(ChatMessage message) async {
    final mine = message.senderId == widget.myUserId;
    if (message.isDeleted) return;

    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply),
              title: const AppText('Reply'),
              onTap: () => Navigator.pop(sheetContext, 'reply'),
            ),
            if (message.kind == 'Text')
              ListTile(
                leading: const Icon(Icons.copy),
                title: const AppText('Copy text'),
                onTap: () => Navigator.pop(sheetContext, 'copy'),
              ),
            ListTile(
              leading: const Icon(Icons.forward),
              title: const AppText('Forward'),
              onTap: () => Navigator.pop(sheetContext, 'forward'),
            ),
            if (mine && message.kind == 'Text')
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const AppText('Edit'),
                onTap: () => Navigator.pop(sheetContext, 'edit'),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const AppText('Delete for me'),
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || choice == null) return;

    switch (choice) {
      case 'reply':
        setState(() {
          _editing = null;
          _replyTo = message;
        });
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message.text ?? ''));
        if (mounted) _toast('Copied.');
      case 'edit':
        setState(() {
          _replyTo = null;
          _editing = message;
          _composer.text = message.text ?? '';
        });
      case 'delete':
        try {
          await widget.repository.deleteForMe(message.messageId);
          await _refresh();
        } on Object catch (error) {
          if (mounted) _toast(_explain(error));
        }
      case 'forward':
        await _forward(message);
    }
  }

  Future<void> _forward(ChatMessage message) async {
    List<Connection> connections;

    try {
      connections = (await widget.repository.connections())
          .where((item) => item.connectionId != widget.connectionId)
          .toList();
    } on Object catch (error) {
      if (mounted) _toast(_explain(error));
      return;
    }

    if (!mounted) return;
    if (connections.isEmpty) {
      _toast('You have no other connections to forward to.');
      return;
    }

    final target = await showModalBottomSheet<Connection>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: AppText('Forward to')),
            for (final item in connections)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(item.fullName),
                onTap: () => Navigator.pop(sheetContext, item),
              ),
          ],
        ),
      ),
    );

    if (target == null || !mounted) return;

    try {
      await widget.repository.forward(message.messageId, target.connectionId);
      if (mounted) _toast('Forwarded to ${target.fullName}.');
    } on Object catch (error) {
      if (mounted) _toast(_explain(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TravelerProfileScreen(
                travelerId: widget.travelerId,
                repository: widget.repository,
                myUserId: widget.myUserId,
              ),
            ),
          ),
          child: Row(
            children: [
              ProfilePhotoAvatar(
                travelerId: widget.travelerId,
                radius: 18,
                backgroundColor: Theme.of(context)
                    .colorScheme.surfaceContainerHighest,
                child: const Icon(Icons.person_outline),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const AppText(
                      'Connected traveler',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _list(context)),
            if (_replyTo != null || _editing != null) _banner(),
            _composerBar(),
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_failure != null && _messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_failure!.userMessage),
            TextButton(
              onPressed: () => _refresh(initial: true),
              child: const AppText('Try again'),
            ),
          ],
        ),
      );
    }

    if (_messages.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(SoloSpacing.lg),
          child: AppText('Say hello! Messages you send appear here.'),
        ),
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(SoloSpacing.md),
      itemCount: _messages.length,
      itemBuilder: (context, index) => _bubble(_messages[index]),
    );
  }

  Widget _bubble(ChatMessage message) {
    final mine = message.senderId == widget.myUserId;
    final replied = message.replyToMessageId == null
        ? null
        : _messages
              .where((m) => m.messageId == message.replyToMessageId)
              .firstOrNull;
    final color = mine ? SoloColors.brand : SoloPalette.white;
    final textColor = mine ? SoloPalette.white : SoloPalette.darkForest;

    final status = !mine
        ? ''
        : message.readAt != null
        ? ' Read'
        : message.deliveredAt != null
        ? ' Delivered'
        : ' Sent';

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _actions(message),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * .78,
          ),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(SoloRadius.lg),
            border: mine ? null : Border.all(color: SoloColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.isForwarded)
                AppText(
                  'Forwarded',
                  style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: textColor.withValues(alpha: .7),
                  ),
                ),
              if (replied != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: textColor.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(SoloRadius.sm),
                  ),
                  child: Text(
                    replied.preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: textColor),
                  ),
                ),
              Text(
                message.preview,
                style: TextStyle(
                  color: message.isDeleted
                      ? textColor.withValues(alpha: .6)
                      : textColor,
                  fontStyle: message.isDeleted ? FontStyle.italic : null,
                ),
              ),
              Text(
                '${_clock(message.sentAt)}${message.editedAt != null ? ' edited' : ''}$status',
                style: TextStyle(
                  fontSize: 10,
                  color: textColor.withValues(alpha: .65),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _clock(DateTime value) {
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _banner() {
    final editing = _editing != null;
    final target = _editing ?? _replyTo!;

    return Container(
      color: SoloColors.surfaceMuted,
      padding: const EdgeInsets.symmetric(horizontal: SoloSpacing.md),
      child: Row(
        children: [
          Icon(editing ? Icons.edit_outlined : Icons.reply, size: 18),
          const SizedBox(width: SoloSpacing.sm),
          Expanded(
            child: Text(
              '${editing ? 'Editing' : 'Replying to'}: ${target.preview}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: 'Cancel',
            icon: const Icon(Icons.close),
            onPressed: () {
              setState(() {
                _replyTo = null;
                _editing = null;
              });
              _composer.clear();
            },
          ),
        ],
      ),
    );
  }

  Widget _composerBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SoloSpacing.sm,
        SoloSpacing.sm,
        SoloSpacing.sm,
        SoloSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('chat_input'),
              controller: _composer,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              textInputAction: TextInputAction.send,
              decoration: InputDecoration(
                hint: AppText('Type a message...'),
                counterText: '',
                filled: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(width: SoloSpacing.sm),
          IconButton.filled(
            key: const Key('chat_send'),
            tooltip: 'Send',
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
