import 'traveler_details_screen.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/solo_services_scope.dart';
import '../../../../core/realtime/realtime_connection.dart';
import '../../../../shared/api/uuid.dart';
import '../../domain/connect_models.dart';
import '../../../trip_planning/domain/trip_models.dart';
import '../../infrastructure/connect_me_realtime.dart';
import '../connect_me_controller.dart';
import '../widgets/traveler_card.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';
import '../../../../core/theme/solo_colors.dart';
import 'package:solomate_flutter/core/location/location_access.dart';

class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({
    super.key,
    required this.traveler,
    this.headerSubtitle,
  });

  final TravelerCardData traveler;

  /// Replaces the "Online"/"Traveler" line under the name (the support chat uses it).
  final String? headerSubtitle;

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  static Color get forest => SoloColors.brand;
  static Color get cream => SoloColors.background;

  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<
    ({String text, DateTime createdAt, bool mine, bool read, String? messageId})
  >
  _messages = [];
  final _filesByMessage = <String, List<ChatFile>>{};
  final _actionMessages = <String, ChatMessage>{};
  ChatMessage? _replyTo;
  bool _messageActionsOpen = false;
  int _messageRefreshGeneration = 0;
  final _contactsByMessage = <String, ChatContact>{};
  final _sharedTripsByMessage = <String, ChatMessage>{};
  final _locationsByMessage = <String, ChatLocation>{};

  // Live mode (a signed-in session with a real connection). Without it the
  // screen keeps its local preview behaviour.
  ConnectMeController? _live;
  String? _connectionId;
  ConnectMeRealtime? _realtime;
  Timer? _poll;
  bool _liveStarted = false;
  bool _sending = false;
  int _markedThrough = 0;
  int _ticks = 0;

  ChatConversation? get _chat {
    final id = widget.traveler.id;

    return _live == null || id == null ? null : _live!.chatFor(id);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_liveStarted) return;
    final live = ConnectMeScope.maybeOf(context);
    final id = widget.traveler.id;
    if (live == null || id == null) return;
    final connectionId = live.connectionIdFor(id);
    if (connectionId == null) return;

    _liveStarted = true;
    _live = live;
    _connectionId = connectionId;
    _isMuted = live.chatFor(id)?.isMuted ?? false;
    _refreshMessages(initial: true);

    final connection =
        context
            .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
            ?.services
            .realtime ??
        const DisabledRealtimeConnection();
    final realtime = ConnectMeRealtime(connection);
    _realtime = realtime;
    realtime.start(
      connectionId,
      onRefresh: () {
        if (mounted) _refreshMessages();
      },
    );
    // Fallback: every 4 s without the hub, a safety net every 32 s with it.
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      _ticks++;
      if (!(realtime.isLive) || _ticks % 8 == 0) _refreshMessages();
    });
  }

  Future<void> _refreshMessages({bool initial = false}) async {
    final live = _live;
    final connectionId = _connectionId;
    if (live == null || connectionId == null) return;

    try {
      final generation = ++_messageRefreshGeneration;
      final latest = await live.repository.messages(connectionId);
      if (!mounted || generation != _messageRefreshGeneration) return;
      latest.sort((a, b) => a.sequence.compareTo(b.sequence));

      final mapped = [
        for (final m in latest)
          if (!m.isDeleted)
            (
              text: m.preview,
              messageId: m.messageId,
              createdAt: m.sentAt,
              mine: m.senderId == live.myUserId,
              read: m.readAt != null,
            ),
      ];

      final metadataChanged = latest.where((m) => !m.isDeleted).any((m) {
        final old = _actionMessages[m.messageId];
        return old == null || old.version != m.version ||
            old.editedAt != m.editedAt || old.deliveredAt != m.deliveredAt ||
            old.readAt != m.readAt || old.replyToMessageId != m.replyToMessageId ||
            old.isForwarded != m.isForwarded;
      });
      if (initial || !listEquals(mapped, _messages) || metadataChanged) {
        final grew = mapped.length != _messages.length;
        setState(() {
          _actionMessages
            ..clear()
            ..addEntries(latest.where((m) => !m.isDeleted)
                .map((m) => MapEntry(m.messageId, m)));
          _locationsByMessage
            ..clear()
            ..addEntries(latest.where((m) => !m.isDeleted && m.location != null)
                .map((m) => MapEntry(m.messageId, m.location!)));
          _sharedTripsByMessage
            ..clear()
            ..addEntries(latest.where((m) => !m.isDeleted && m.sharedTrip != null)
                .map((m) => MapEntry(m.messageId, m)));
          _contactsByMessage
            ..clear()
            ..addEntries(latest.where((m) => !m.isDeleted && m.contact != null)
                .map((m) => MapEntry(m.messageId, m.contact!)));
          _filesByMessage
            ..clear()
            ..addEntries(
              latest
                  .where((m) => !m.isDeleted)
                  .map((m) => MapEntry(m.messageId, m.files)),
            );
          _messages
            ..clear()
            ..addAll(mapped);
        });
        if (initial || grew) _scrollToEnd();
      }

      final incoming = latest
          .where((m) => m.senderId != live.myUserId && !m.isDeleted)
          .toList();
      if (incoming.isNotEmpty && incoming.last.sequence > _markedThrough) {
        _markedThrough = incoming.last.sequence;
        live.repository
            .markRead(connectionId, _markedThrough)
            .catchError((Object _) {});
      }
    } on Object catch (error) {
      if (mounted && initial) {
        _showChatFeedback(ConnectMeController.explain(error));
      }
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  PopupMenuItem<String> _chatMenuItem(
    String value,
    String label,
    IconData icon,
  ) {
    return PopupMenuItem<String>(
      value: value,
      height: 48,
      child: Row(
        children: [
          Icon(icon, size: 22, color: const Color(0xFF111B21)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                color: SoloColors.text,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleChatMenu(String action) async {
    switch (action) {
      case 'profile':
        _openProfile();
        return;

      case 'close':
        Navigator.of(context).pop();
        return;

      case 'mute':
        _toggleMute();
        return;

      case 'report':
        await _showReportDialog();
        return;

      case 'block':
        await _showBlockDialog();
        return;

      case 'clear':
        await _clearChat();
        return;

      case 'delete':
        await _deleteChat();
        return;
    }
  }

  void _showChatFeedback(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(message, style: const TextStyle(fontSize: 14)),
        ),
      );
  }

  Future<String?> _showChatChoices({
    required String title,
    required String description,
    required List<String> choices,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          backgroundColor: SoloColors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: SoloColors.text,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                description,
                style: TextStyle(
                  color: SoloColors.textMuted,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
            ),
            for (final choice in choices)
              SimpleDialogOption(
                onPressed: () {
                  Navigator.of(dialogContext).pop(choice);
                },
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.radio_button_unchecked,
                      color: forest,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        choice,
                        style: TextStyle(
                          fontSize: 16,
                          color: SoloColors.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF111111),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<bool> _confirmChatAction({
    required String title,
    required String message,
    required String actionLabel,
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: SoloColors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 20,
              color: SoloColors.text,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            message,
            style: TextStyle(
              fontSize: 15,
              color: SoloColors.textMuted,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF111111),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: TextButton.styleFrom(
                foregroundColor: destructive ? const Color(0xFFD32F2F) : forest,
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(actionLabel),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  Future<void> _showReportDialog() async {
    final reason = await _showChatChoices(
      title: 'Report traveler',
      description: 'Why are you reporting ${widget.traveler.name}?',
      choices: const [
        'Spam',
        'Harassment',
        'Inappropriate content',
        'Fake profile',
        'Other',
      ],
    );

    if (!mounted || reason == null) return;

    final live = _live;
    final travelerId = widget.traveler.id;
    final confirmed = await _confirmChatAction(
      title: 'Report ${widget.traveler.name}?',
      message: live == null
          ? 'Selected reason: $reason. '
                'No report will be submitted in this preview.'
          : 'Selected reason: $reason. Our team will review this report.',
      actionLabel: 'Report',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    if (live == null || travelerId == null) {
      _showChatFeedback('Report submission requires backend integration.');
      return;
    }
    try {
      await live.report(travelerId, reason);
      _showChatFeedback('Report sent. Thank you for keeping SoloMate safe.');
    } on Object catch (error) {
      _showChatFeedback(ConnectMeController.explain(error));
    }
  }

  Future<void> _showBlockDialog() async {
    final confirmed = await _confirmChatAction(
      title: 'Block ${widget.traveler.name}?',
      message: _live == null
          ? 'Blocking requires backend integration. '
                'No account will be blocked in this preview.'
          : 'They will no longer be able to message you or find you in Connect Me.',
      actionLabel: 'Block',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    final live = _live;
    final travelerId = widget.traveler.id;
    if (live == null || travelerId == null) {
      _showChatFeedback('Blocking requires backend integration.');
      return;
    }
    try {
      await live.block(travelerId);
      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      _showChatFeedback(ConnectMeController.explain(error));
    }
  }

  Future<void> _clearChat() async {
    final confirmed = await _confirmChatAction(
      title: 'Clear chat?',
      message: _live == null
          ? 'Remove all messages from this local preview conversation?'
          : 'Hide all messages in this chat for you only?',
      actionLabel: 'Clear',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    final live = _live;
    final chat = _chat;
    if (live != null && chat != null) {
      try {
        await live.clearChat(chat);
        await _refreshMessages();
        _showChatFeedback('Chat cleared for you.');
      } on Object catch (error) {
        _showChatFeedback(ConnectMeController.explain(error));
      }
      return;
    }

    setState(() {
      _messages.clear();
      _attachmentsOpen = false;
    });

    _showChatFeedback('Local messages cleared.');
  }

  Future<void> _deleteChat() async {
    final confirmed = await _confirmChatAction(
      title: 'Delete chat?',
      message: _live == null
          ? 'Clear this local preview conversation and close the screen? '
                'No server conversation will be deleted.'
          : 'Remove this chat from your list? '
                'It comes back if a new message arrives.',
      actionLabel: 'Delete',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    final live = _live;
    final chat = _chat;
    if (live != null && chat != null) {
      try {
        await live.deleteChat(chat);
      } on Object catch (error) {
        _showChatFeedback(ConnectMeController.explain(error));
        return;
      }
      if (mounted) Navigator.of(context).pop();
      return;
    }

    setState(() {
      _messages.clear();
      _controller.clear();
      _attachmentsOpen = false;
    });

    Navigator.of(context).pop();
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      connectMeRoute<void>(
        context,
        (_) =>
            TravelerDetailsScreen(traveler: widget.traveler, isConnected: true),
      ),
    );
  }

  void _sendMessage() {
    final message = _controller.text.trim();

    if (message.isEmpty) return;

    if (_live != null) {
      _sendLive(message);
      return;
    }
    if (ConnectMeScope.maybeOf(context) != null) {
      _showChatFeedback('You are not connected with this traveler yet.');
      return;
    }

    setState(() {
      _messages.add((
        text: message,
        messageId: null,
        createdAt: DateTime.now(),
        mine: true,
        read: false,
      ));
      _controller.clear();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendLive(String message) async {
    final live = _live;
    final connectionId = _connectionId;
    if (live == null || connectionId == null || _sending) return;

    setState(() => _sending = true);
    try {
      final reply = _replyTo;
      await live.repository.sendText(connectionId: connectionId, text: message,
          replyToMessageId: reply?.messageId);
      if (!mounted) return;
      if (_controller.text.trim() == message) _controller.clear();
      if (_replyTo?.messageId == reply?.messageId) {
        setState(() => _replyTo = null);
      }
      await _refreshMessages();
      _scrollToEnd();
    } on Object catch (error) {
      _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _realtime?.stop();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final traveler = widget.traveler;
    final scope = ConnectMeScope.maybeOf(context);
    if ((scope != null || traveler.id != null) &&
        (_live == null || traveler.id == null ||
            scope?.connectionIdFor(traveler.id!) != _connectionId)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chat')),
        body: const Center(
          child: Text('Chat is unavailable until you are connected.'),
        ),
      );
    }
    final photo = traveler.photoUrl;

    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        toolbarHeight: 78,
        automaticallyImplyLeading: false,
        backgroundColor: cream,
        foregroundColor: forest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 10,
        flexibleSpace: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/connect_me/chat_header_background.png',
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
          ],
        ),
        title: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(
                Icons.arrow_back,
                color: SoloColors.text,
                size: 24,
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: _openProfile,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ProfilePhotoAvatar(
                    travelerId: traveler.id,
                    radius: 27,
                    backgroundColor: SoloColors.surfaceMuted,
                    previewImage: photo == null || photo.isEmpty
                        ? null
                        : photo.startsWith('assets/')
                        ? AssetImage(photo)
                        : NetworkImage(photo),
                    child: Icon(Icons.person_rounded, color: forest),
                  ),
                  if (traveler.isOnline)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          color: const Color(0xFF36C900),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: InkWell(
                onTap: _openProfile,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            traveler.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: SoloColors.text,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (traveler.isVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            color: Color(0xFF0096FF),
                            size: 19,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.headerSubtitle ??
                          (traveler.isOnline ? 'Online' : 'Traveler'),
                      style: TextStyle(
                        color: forest,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 5),
            PopupMenuButton<String>(
              tooltip: 'Conversation options',
              color: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 6,
              offset: const Offset(0, 44),
              constraints: const BoxConstraints(minWidth: 235, maxWidth: 285),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              icon: Icon(
                Icons.more_vert,
                color: SoloColors.text,
                size: 24,
              ),
              onSelected: _handleChatMenu,
              itemBuilder: (_) => [
                _chatMenuItem(
                  'profile',
                  'Contact info',
                  Icons.info_outline_rounded,
                ),
                _chatMenuItem(
                  'mute',
                  _isMuted ? 'Unmute' : 'Mute',
                  _isMuted
                      ? Icons.notifications_outlined
                      : Icons.notifications_off_outlined,
                ),
                _chatMenuItem('close', 'Close chat', Icons.cancel_outlined),
                const PopupMenuDivider(),
                _chatMenuItem('report', 'Report', Icons.flag_outlined),
                _chatMenuItem('block', 'Block', Icons.block_rounded),
                _chatMenuItem(
                  'clear',
                  'Clear chat',
                  Icons.remove_circle_outline,
                ),
                _chatMenuItem(
                  'delete',
                  'Delete chat',
                  Icons.delete_outline_rounded,
                ),
              ],
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/images/connect_me/chat_wallpaper.png'),
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: _messages.isEmpty
                    ? Center(
                        child: Text(
                          'Start your conversation!',
                          style: TextStyle(color: forest),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];

                          final showDate =
                              index == 0 ||
                              !DateUtils.isSameDay(
                                _messages[index - 1].createdAt,
                                message.createdAt,
                              );

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showDate)
                                _messageDateDivider(message.createdAt),
                              _withMessageActions(
                                message.messageId,
                                message.mine,
                                message.mine
                                    ? _outgoingMessageBubble(
                                        message.text,
                                        message.createdAt,
                                        live: _live != null,
                                        read: message.read,
                                      )
                                    : _incomingMessageBubble(
                                        message.text,
                                        message.createdAt,
                                      ),
                              ),
                              _fileLinks(message.messageId, message.mine),
                              _contactCard(message.messageId, message.mine),
                              _sharedTripCard(message.messageId, message.mine),
                              _locationLink(message.messageId, message.mine),
                            ],
                          );
                        },
                      ),
              ),
              _messageComposer(),
            ],
          ),
        ),
      ),
    );
  }

  bool _isMuted = false;

  Future<void> _toggleMute() async {
    final live = _live;
    final chat = _chat;
    if (live != null && chat != null) {
      try {
        await live.setMuted(chat, !chat.isMuted);
        if (!mounted) return;
        final muted = _chat?.isMuted ?? !chat.isMuted;
        setState(() => _isMuted = muted);
        _showChatFeedback(muted ? 'Chat muted' : 'Chat unmuted');
      } on Object catch (error) {
        _showChatFeedback(ConnectMeController.explain(error));
      }
      return;
    }

    setState(() {
      _isMuted = !_isMuted;
    });

    _showChatFeedback(
      _isMuted ? 'Muted in local preview' : 'Unmuted in local preview',
    );
  }

  bool _attachmentsOpen = false;

  String _messageDateLabel(DateTime date) {
    final today = DateUtils.dateOnly(DateTime.now());
    final messageDay = DateUtils.dateOnly(date.toLocal());

    final yesterday = DateTime(today.year, today.month, today.day - 1);

    final daysAgo = DateTime.utc(today.year, today.month, today.day)
        .difference(
          DateTime.utc(messageDay.year, messageDay.month, messageDay.day),
        )
        .inDays;

    if (DateUtils.isSameDay(messageDay, today)) {
      return 'Today';
    }

    if (DateUtils.isSameDay(messageDay, yesterday)) {
      return 'Yesterday';
    }

    if (daysAgo >= 2 && daysAgo <= 6) {
      const weekdays = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];

      return weekdays[messageDay.weekday - 1];
    }

    return '${messageDay.month}/${messageDay.day}/${messageDay.year}';
  }

  Widget _messageDateDivider(DateTime date) {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 5, bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: SoloColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE5E5DC)),
        ),
        child: Text(
          _messageDateLabel(date),
          style: TextStyle(
            color: SoloColors.textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  String _messageTimeLabel(DateTime date) {
    final local = date.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;

    final minute = local.minute.toString().padLeft(2, '0');

    final period = local.hour < 12 ? 'AM' : 'PM';

    return '$hour:$minute $period';
  }

  Widget _incomingMessageBubble(String message, DateTime createdAt) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(11, 8, 9, 6),
        decoration: BoxDecoration(
          color: SoloColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(3),
            topRight: Radius.circular(10),
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(10),
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 7,
          runSpacing: 3,
          children: [
            Text(
              message,
              style: TextStyle(
                color: SoloColors.text,
                fontSize: 16,
                height: 1.3,
              ),
            ),
            Text(
              _messageTimeLabel(createdAt),
              style: TextStyle(color: SoloColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _outgoingMessageBubble(
    String message,
    DateTime createdAt, {
    bool live = false,
    bool read = false,
  }) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(11, 8, 9, 6),
        decoration: BoxDecoration(
          color: const Color(0xFFD9FDD3),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(10),
            topRight: Radius.circular(3),
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(10),
          ),
          boxShadow: [
            BoxShadow(
              color: forest.withValues(alpha: 0.05),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 7,
          runSpacing: 3,
          children: [
            Text(
              message,
              style: TextStyle(
                color: SoloColors.text,
                fontSize: 16,
                height: 1.3,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _messageTimeLabel(createdAt),
                  style: TextStyle(
                    color: SoloColors.textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 3),
                Tooltip(
                  message: !live
                      ? 'Added locally - not delivered'
                      : read
                      ? 'Read'
                      : 'Sent',
                  child: Icon(
                    live && read ? Icons.done_all_rounded : Icons.check_rounded,
                    color: live && read
                        ? const Color(0xFF159447)
                        : const Color(0xFF667781),
                    size: 15,
                    semanticLabel: !live
                        ? 'Added locally'
                        : read
                        ? 'Read'
                        : 'Sent',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _withMessageActions(String? messageId, bool mine, Widget bubble) {
    final record = _actionMessages[messageId];
    if (record == null || _live == null) return bubble;
    final replied = _actionMessages[record.replyToMessageId];
    return Column(
      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (record.isForwarded)
          Text('Forwarded', style: TextStyle(color: forest, fontSize: 11)),
        if (record.replyToMessageId != null)
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
            margin: const EdgeInsets.only(bottom: 3),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: const Color(0xFFE3EEE1),
              borderRadius: BorderRadius.circular(8)),
            child: Text('Reply to: ${replied?.preview ?? 'Message unavailable'}',
              maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: forest, fontSize: 12)),
          ),
        GestureDetector(
          key: ValueKey('chat-message-actions-${record.messageId}'),
          onTap: () => _showMessageActions(record.messageId),
          onLongPress: () => _showMessageActions(record.messageId),
          onSecondaryTap: () => _showMessageActions(record.messageId),
          child: bubble,
        ),
        if (record.editedAt != null)
          Padding(padding: EdgeInsets.only(bottom: 4),
            child: Text('Edited', style: TextStyle(color: forest, fontSize: 11))),
      ],
    );
  }

  Widget _replyBanner() {
    final reply = _replyTo!;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(color: const Color(0xFFE3EEE1),
        borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Padding(padding: EdgeInsets.all(10), child: Icon(Icons.reply, color: forest)),
        Expanded(child: Text('Replying to: ${reply.preview}', maxLines: 2,
          overflow: TextOverflow.ellipsis, style: TextStyle(color: forest))),
        IconButton(tooltip: 'Cancel reply', onPressed: _sending ? null : () {
          setState(() => _replyTo = null);
        }, icon: Icon(Icons.close, color: forest)),
      ]),
    );
  }

  Future<void> _showMessageActions(String messageId) async {
    final live = _live;
    final message = _actionMessages[messageId];
    if (live == null || message == null || message.isDeleted || _sending || _messageActionsOpen) return;
    _messageActionsOpen = true;
    final mine = message.senderId == live.myUserId;
    final isText = message.kind == 'Text';
    final canForward = const ['Text', 'Location', 'Contact'].contains(message.kind);
    try {
      final action = await showModalBottomSheet<String>(
        context: context, showDragHandle: true, isScrollControlled: true,
        builder: (ctx) => SafeArea(child: ListView(shrinkWrap: true, children: [
          ListTile(title: Text(message.preview, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: const Text('Message actions')),
          ListTile(leading: const Icon(Icons.reply), title: const Text('Reply'),
            onTap: () => Navigator.pop(ctx, 'reply')),
          if (isText) ListTile(leading: const Icon(Icons.copy), title: const Text('Copy text'),
            onTap: () => Navigator.pop(ctx, 'copy')),
          if (mine && isText && message.version.isNotEmpty)
            ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Edit message'),
              onTap: () => Navigator.pop(ctx, 'edit')),
          if (canForward) ListTile(leading: const Icon(Icons.forward), title: const Text('Forward'),
            onTap: () => Navigator.pop(ctx, 'forward')),
          if (mine) ListTile(leading: const Icon(Icons.info_outline), title: const Text('Message info'),
            onTap: () => Navigator.pop(ctx, 'info')),
          ListTile(leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text('Delete for me'), onTap: () => Navigator.pop(ctx, 'delete')),
        ])),
      );
      if (!mounted || action == null) return;
      switch (action) {
        case 'reply':
          setState(() { _replyTo = message; _attachmentsOpen = false; });
          break;
        case 'copy':
          if (!isText) return;
          await Clipboard.setData(ClipboardData(text: message.text ?? ''));
          if (mounted) _showChatFeedback('Copied.');
          break;
        case 'edit':
          if (!mine || !isText) return;
          await _editTextMessage(message);
          break;
        case 'forward':
          if (canForward) await _forwardChatMessage(message);
          break;
        case 'info':
          await _showMessageInfo(message);
          break;
        case 'delete':
          final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
            title: const Text('Delete for me?'),
            content: const Text('This hides the message only for you. The other traveler can still see it.'),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete'))]));
          if (!mounted || confirmed != true) return;
          await live.repository.deleteForMe(message.messageId);
          if (!mounted) return;
          if (_replyTo?.messageId == message.messageId) setState(() => _replyTo = null);
          await _refreshMessages();
          if (mounted) _showChatFeedback('Message deleted for you.');
          break;
      }
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      _messageActionsOpen = false;
    }
  }

  Future<void> _editTextMessage(ChatMessage message) async {
    var text = message.text ?? '';
    final formKey = GlobalKey<FormState>();
    final updated = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Edit message'),
      content: Form(key: formKey, child: TextFormField(
        initialValue: text, autofocus: true, minLines: 1, maxLines: 5,
        onChanged: (value) => text = value,
        validator: (value) => (value?.trim().isEmpty ?? true) ? 'Enter a message.' : null,
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () {
          if (formKey.currentState?.validate() ?? false) Navigator.pop(ctx, text.trim());
        }, child: const Text('Save'))],
    ));
    if (!mounted || updated == null || updated == message.text) return;
    await _live!.repository.edit(message, updated);
    if (mounted) await _refreshMessages();
  }

  Future<void> _forwardChatMessage(ChatMessage message) async {
    final live = _live!;
    final targets = (await live.repository.connections())
        .where((c) => c.connectionId != message.connectionId).toList();
    if (!mounted) return;
    if (targets.isEmpty) { _showChatFeedback('You have no other connections to forward to.'); return; }
    final target = await showModalBottomSheet<Connection>(context: context,
      showDragHandle: true, isScrollControlled: true, builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const ListTile(title: Text('Forward to')),
          for (final c in targets) ListTile(leading: const Icon(Icons.person_outline),
            title: Text(c.fullName), onTap: () => Navigator.pop(ctx, c)),
        ])));
    if (!mounted || target == null) return;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Forward to ${target.fullName}?'),
      content: Text(message.kind == 'Location' || message.kind == 'Contact'
          ? 'This shares the original location or contact details with another traveler. Only continue if you have permission to share them.'
          : 'Send a copy of this message to your selected connection?'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Forward'))]));
    if (!mounted || confirmed != true) return;
    await live.repository.forward(message.messageId, target.connectionId);
    if (mounted) _showChatFeedback('Forwarded to ${target.fullName}.');
  }

  Future<void> _showMessageInfo(ChatMessage message) async {
    String when(DateTime? date) => date == null ? 'Not recorded' : date.toLocal().toString().split('.').first;
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Message info'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Sent: ${when(message.sentAt)}'),
        Text('Delivered: ${when(message.deliveredAt)}'),
        Text('Read: ${when(message.readAt)}'),
        if (message.editedAt != null) Text('Edited: ${when(message.editedAt)}'),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))]));
  }

  Widget _messageComposer() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, child) {
        final hasMessage = value.text.trim().isNotEmpty;

        return Container(
          color: cream,
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_sending) const LinearProgressIndicator(),
              if (_replyTo != null) _replyBanner(),
              if (_pendingFile != null && !_sending)
                Row(
                  children: [
                    const Expanded(child: Text('File not sent yet.')),
                    TextButton(
                      onPressed: _retryFile,
                      child: const Text('Retry'),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _pendingFile = null;
                        _pendingFileMessageId = null;
                      }),
                      child: const Text('Discard'),
                    ),
                  ],
                ),
              if (_attachmentsOpen) _attachmentPanel(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 52),
                      decoration: BoxDecoration(
                        color: SoloColors.surface,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: const Color(0xFFE2E5DC)),
                        boxShadow: [
                          BoxShadow(
                            color: forest.withValues(alpha: 0.07),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          IconButton(
                            tooltip: 'Attachments',
                            onPressed: () {
                              FocusScope.of(context).unfocus();
                              setState(() {
                                _attachmentsOpen = !_attachmentsOpen;
                              });
                            },
                            icon: Icon(
                              Icons.attach_file_rounded,
                              color: SoloColors.text,
                              size: 25,
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _sendMessage(),
                              style: TextStyle(
                                fontSize: 16,
                                color: SoloColors.text,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Type a message',
                                hintStyle: TextStyle(
                                  fontSize: 15,
                                  color: Color(0xFF69736E),
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                        ],
                      ),
                    ),
                  ),
                  if (hasMessage) ...[
                    const SizedBox(width: 7),
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF36B900),
                            Color(0xFF08732B),
                            Color(0xFF004421),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: forest.withValues(alpha: 0.20),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Send message',
                          onPressed: _sendMessage,
                          icon: const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  ChatFile? _pendingFile;
  String? _pendingFileMessageId;

  Future<void> _pickAndSendFile(String type) async {
    final live = _live;
    final connection = _connectionId;
    if (live == null || connection == null || _sending) return;
    if (_pendingFile != null) {
      _showChatFeedback('Retry or discard the pending file first.');
      return;
    }
    setState(() {
      _sending = true;
      _attachmentsOpen = false;
    });
    try {
      final bool pdf = type == 'Document';
      final int max = (pdf ? 10 : 5) * 1024 * 1024;
      final String name;
      final Uint8List bytes;
      if (type == 'Camera') {
        final picked = await ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
        );
        if (picked == null || !mounted) return;
        if (await picked.length() > max) {
          _showChatFeedback('Photo must be 5 MB or smaller.');
          return;
        }
        name = picked.name;
        bytes = await picked.readAsBytes();
      } else {
        final picked = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: pdf ? ['pdf'] : ['jpg', 'jpeg', 'png', 'webp'],
        );
        if (picked == null || !mounted) return;
        final pickedLength = await picked.length();
        if (pickedLength == null || pickedLength > max) {
          _showChatFeedback(
            pdf
                ? 'PDF must be 10 MB or smaller.'
                : 'Photo must be 5 MB or smaller.',
          );
          return;
        }
        name = picked.name;
        bytes = await picked.readAsBytes();
      }
      if (!mounted) return;
      if (bytes.isEmpty || bytes.length > max) {
        _showChatFeedback('File is empty or too large.');
        return;
      }
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(pdf ? 'Send PDF?' : 'Send photo?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!pdf)
                SizedBox(
                  height: 140,
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Text('Preview unavailable'),
                  ),
                ),
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
              const Text('This file will be shared with this connection.'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Send'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      final file = await live.repository.uploadFile(connection, name, bytes);
      if (!mounted) return;
      _pendingFile = file;
      _pendingFileMessageId = newUuid();
      await _submitPendingFile();
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _submitPendingFile() async {
    final live = _live;
    final connection = _connectionId;
    final file = _pendingFile;
    final clientId = _pendingFileMessageId;
    if (live == null || connection == null || file == null || clientId == null)
      return;
    await live.repository.sendFile(connection, file, clientId);
    if (!mounted) return;
    setState(() {
      _pendingFile = null;
      _pendingFileMessageId = null;
    });
    await _refreshMessages();
    _scrollToEnd();
  }

  Future<void> _retryFile() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await _submitPendingFile();
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openFile(ChatFile file) async {
    final live = _live;
    if (live == null || _openingFile) return;
    _openingFile = true;
    try {
      final bytes = await live.repository.downloadFile(file);
      if (!mounted) return;
      final name = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9_. -]'), '_');
      final safeName = name.isEmpty || name.startsWith('.')
          ? 'attachment'
          : name;
      if (file.mimeType.startsWith('image/')) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(
              file.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            content: Image.memory(
              bytes,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Text('Unable to display photo.'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      } else {
        await FilePicker.saveFile(
          fileName: safeName,
          bytes: bytes,
          mimeType: 'application/pdf',
        );
      }
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      _openingFile = false;
    }
  }

  bool _openingFile = false;

  Widget _fileLinks(String? messageId, bool mine) {
    final files = _filesByMessage[messageId] ?? const <ChatFile>[];
    return Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        for (final file in files)
          Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _openFile(file),
              icon: Icon(
                file.mimeType.startsWith('image/')
                    ? Icons.image
                    : Icons.download,
              ),
              label: Text(
                file.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _shareLocation() async {
    final live = _live;
    final connection = _connectionId;
    if (live == null || connection == null || _sending) return;
    setState(() {
      _sending = true;
      _attachmentsOpen = false;
    });
    try {
      // Never request a position in the background or on screen entry.
      if (!kIsWeb) {
        // Asks the standard way and offers Settings when blocked or off.
        await LocationAccessGuide.ensure(
          purpose: 'share your location in this chat',
          interactive: true,
        );
        if (!await Geolocator.isLocationServiceEnabled()) {
          _showChatFeedback('Turn on Location in your device settings.');
          return;
        }
        var permission = await Geolocator.checkPermission();
        if (permission != LocationPermission.always &&
            permission != LocationPermission.whileInUse) {
          _showChatFeedback('Allow location access in your device settings.');
          return;
        }
      }
      // On web, getCurrentPosition invokes the browser permission prompt.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      final exact = ChatLocation(latitude: position.latitude,
          longitude: position.longitude, label: 'Shared location');
      if (!exact.isValid) {
        _showChatFeedback('A valid location could not be obtained.');
        return;
      }
      // Default to a rounded point; precise sharing requires a separate tap.
      final approximate = ChatLocation(
        latitude: double.parse(position.latitude.toStringAsFixed(3)),
        longitude: double.parse(position.longitude.toStringAsFixed(3)),
        label: 'Approximate location',
      );
      final selected = await showDialog<ChatLocation>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Share your location?'),
          content: Text('Send a one-time location to ${widget.traveler.name}. '
              'It will be saved in this chat and can be copied by the recipient. '
              'Approximate sharing rounds the coordinates; precise sharing sends '
              'the position reported by your device. No live tracking.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, exact), child: const Text('Share precise')),
            FilledButton(onPressed: () => Navigator.pop(ctx, approximate),
                child: const Text('Share approximate')),
          ],
        ),
      );
      if (!mounted || selected == null) return;
      await live.repository.sendLocation(connectionId: connection, location: selected);
      if (!mounted) return;
      await _refreshMessages();
      _scrollToEnd();
    } on LocationServiceDisabledException {
      _showChatFeedback('Turn on Location and try again.');
    } on PermissionDeniedException {
      _showChatFeedback('Location permission was denied. Check your device or browser settings.');
    } on TimeoutException {
      _showChatFeedback('Location timed out. Try again with a better GPS signal.');
    } on Object catch (error) {
      _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _locationLink(String? messageId, bool mine) {
    final location = _locationsByMessage[messageId];
    if (location == null) return const SizedBox.shrink();
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Card(
        color: mine ? const Color(0xFFD9FDD3) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(location.label?.isNotEmpty == true ? location.label! : 'Shared location',
                style: TextStyle(color: forest, fontWeight: FontWeight.w600)),
            TextButton.icon(
              icon: const Icon(Icons.location_on_outlined),
              label: const Text('Open in Google Maps'),
              onPressed: () async {
                try {
                  if (!await launchUrl(location.mapsUri,
                      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication)) {
                    _showChatFeedback('Unable to open Google Maps.');
                  }
                } on Object {
                  _showChatFeedback('Unable to open Google Maps.');
                }
              },
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _shareContact() async {
    final live = _live;
    final connection = _connectionId;
    if (live == null || connection == null || _sending || !mounted) return;
    setState(() {
      _sending = true;
      _attachmentsOpen = false;
    });
    try {
      var name = '';
      var phone = '';
      // The web app uses manual entry. Only mobile invokes the native picker.
      if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
        final usePicker = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Share a contact'),
            content: const Text('Choose one contact from your phone or enter a name and number manually.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Enter manually')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Choose contact')),
            ],
          ),
        );
        if (!mounted || usePicker == null) return;
        if (usePicker) {
          try {
            final picked = await FlutterNativeContactPicker().selectPhoneNumber();
            if (!mounted || picked == null) return;
            name = picked.fullName ?? '';
            phone = picked.selectedPhoneNumber ??
                ((picked.phoneNumbers?.isNotEmpty ?? false)
                    ? picked.phoneNumbers!.first : '');
          } on Object {
            if (!mounted) return;
            _showChatFeedback('Contact picker unavailable. Enter the details manually.');
          }
        }
      }
      if (!mounted) return;
      final formKey = GlobalKey<FormState>();
      final selected = await showDialog<ChatContact>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirm contact sharing'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Only share contact details you have permission to share. The name and number will be saved in this conversation.'),
                const SizedBox(height: 16),
                TextFormField(
                  initialValue: name,
                  decoration: const InputDecoration(labelText: 'Contact name'),
                  maxLength: 100,
                  onChanged: (value) => name = value,
                  validator: (value) => (value == null || value.trim().isEmpty || value.length > 100)
                      ? 'Enter a name (up to 100 characters).' : null,
                ),
                TextFormField(
                  initialValue: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone number'),
                  maxLength: 32,
                  onChanged: (value) => phone = value,
                  validator: (value) => (value == null || value.trim().isEmpty || value.length > 32)
                      ? 'Enter a phone number (up to 32 characters).' : null,
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel')),
            FilledButton(onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              Navigator.pop(dialogContext, ChatContact(
                displayName: name.trim(), phoneNumber: phone.trim()));
            }, child: const Text('Share contact')),
          ],
        ),
      );
      if (!mounted || selected == null || !selected.isValid) return;
      await live.repository.sendContact(connectionId: connection, contact: selected);
      if (mounted) await _refreshMessages();
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _contactCard(String? messageId, bool mine) {
    final contact = _contactsByMessage[messageId];
    if (contact == null) return const SizedBox.shrink();
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Card(
        color: mine ? const Color(0xFFD9FDD3) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.contact_phone_outlined, color: forest),
            Text(contact.displayName, style: TextStyle(
                color: forest, fontWeight: FontWeight.w600)),
            SelectableText(contact.phoneNumber,
                style: TextStyle(color: forest)),
            TextButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('Copy number'),
              onPressed: () async {
                try {
                  await Clipboard.setData(ClipboardData(text: contact.phoneNumber));
                  if (mounted) _showChatFeedback('Phone number copied.');
                } on Object {
                  if (mounted) _showChatFeedback('Unable to copy number.');
                }
              },
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _shareTripPlan() async {
    final live = _live;
    final connection = _connectionId;
    if (live == null || connection == null || _sending || !mounted) return;
    setState(() { _sending = true; _attachmentsOpen = false; });
    try {
      final trips = await live.repository.shareableTrips();
      if (!mounted) return;
      if (trips.isEmpty) {
        _showChatFeedback('No saved trips to share. Create a trip in Trip Planning first.');
        return;
      }
      final trip = await showDialog<TripListItem>(context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Choose a trip plan'),
          content: SizedBox(width: 420, height: 320,
            child: ListView.separated(itemCount: trips.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (_, i) { final t = trips[i];
                return ListTile(leading: const Icon(Icons.map_outlined),
                  title: Text(t.title),
                  subtitle: Text('${t.districtName} · ${_tripDate(t.startDate)} – ${_tripDate(t.endDate)}\n${t.totalStops} places'),
                  onTap: () => Navigator.pop(ctx, t));
              })),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))],
        ));
      if (!mounted || trip == null) return;
      final confirm = await showDialog<bool>(context: context,
        builder: (ctx) => AlertDialog(title: const Text('Share trip plan?'),
          content: Text('Share ${trip.title}, including its travel dates and itinerary, with ${widget.traveler.name}? '
            'This creates a read-only copy in this conversation. Private notes and current GPS location are not included.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Share trip'))]));
      if (!mounted || confirm != true) return;
      await live.repository.sendTripShare(connectionId: connection,
        tripId: trip.tripId, clientMessageId: newUuid());
      if (mounted) await _refreshMessages();
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _tripDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  bool _savingSharedTrip = false;
  final _savedSharedMessages = <String>{};

  Future<void> _saveSharedTrip(ChatMessage message) async {
    final live = _live;
    final trip = message.sharedTrip;
    if (live == null || trip == null || _savingSharedTrip || !mounted ||
        _savedSharedMessages.contains(message.messageId)) return;
    setState(() => _savingSharedTrip = true);
    try {
      final slNow = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final today = DateTime(slNow.year, slNow.month, slNow.day);
      final original = DateTime.tryParse(trip.startDate);
      final initial = original == null || original.isBefore(today) ? today : original;
      final last = initial.add(const Duration(days: 366));
      final date = await showDatePicker(context: context, initialDate: initial,
        firstDate: today, lastDate: last, helpText: 'Choose your trip start date');
      if (!mounted || date == null) return;
      final dateText = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Save to My Trips?'),
        content: Text('Create your own copy of ${trip.title}, starting $dateText. All shared stops and visit times will be copied. The route starts and ends at a public location in the district. Review your route and timings before travelling. The sender’s trip stays unchanged.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save trip'))]));
      if (!mounted || confirm != true) return;
      await live.repository.saveSharedTrip(message.connectionId, message.sequence, dateText);
      if (!mounted) return;
      setState(() => _savedSharedMessages.add(message.messageId));
      _showChatFeedback('Trip saved! Open Trip Planning > My Trips to view, edit or start your copy.');
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error));
    } finally {
      if (mounted) setState(() => _savingSharedTrip = false);
    }
  }

  Widget _sharedTripCard(String? messageId, bool mine) {
    final message = _sharedTripsByMessage[messageId];
    final trip = message?.sharedTrip;
    if (message == null || trip == null) return const SizedBox.shrink();
    return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 290),
        child: Card(color: mine ? const Color(0xFFD9FDD3) : Colors.white,
          child: Padding(padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [Icon(Icons.map_outlined, color: forest), SizedBox(width: 8),
                  Text('Trip plan', style: TextStyle(color: forest, fontWeight: FontWeight.w700))]),
                const SizedBox(height: 6),
                Text(trip.title, style: TextStyle(color: forest, fontWeight: FontWeight.bold)),
                Text(trip.districtName), Text('${trip.startDate} – ${trip.endDate}'),
                Text('${trip.days.length} days · ${trip.placeCount} places'),
                TextButton.icon(icon: const Icon(Icons.visibility_outlined),
                  label: const Text('View full itinerary'),
                  onPressed: () => _openSharedTrip(message, mine)),
                if (!mine) FilledButton.icon(
                  onPressed: _savingSharedTrip || _savedSharedMessages.contains(message.messageId) ? null : () => _saveSharedTrip(message),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: Text(_savedSharedMessages.contains(message.messageId) ? 'Saved to My Trips' : 'Save to My Trips')), 
              ])))));
  }

  Future<void> _openSharedTrip(ChatMessage message, bool mine) async {
    final live = _live;
    final trip = message.sharedTrip;
    if (live == null || trip == null || !mounted) return;
    // Resolve provider references only when the traveler opens the snapshot.
    final needsLookup = trip.days.any((d) => d.places.any((p) => p.name == 'Google Maps place reference'));
    final lookup = needsLookup ? live.repository.sharedTripPlaceDetails(message.connectionId, message.sequence)
        : Future.value(<String, SharedTripPlaceDetails>{});
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text(trip.title),
      content: SizedBox(width: 440, height: MediaQuery.sizeOf(ctx).height * .58,
        child: FutureBuilder<Map<String, SharedTripPlaceDetails>>(future: lookup,
          builder: (context, snapshot) {
            final details = snapshot.data ?? const <String, SharedTripPlaceDetails>{};
            return ListView(children: [
              Text(trip.districtName), Text('${trip.startDate} – ${trip.endDate}'),
              Text('${trip.placeCount} places · Shared itinerary · Read only'),
              const Text('Planned times in Sri Lanka (UTC+05:30)'),
              if (snapshot.connectionState == ConnectionState.waiting) const LinearProgressIndicator(),
              if (snapshot.hasError) const Text('Some Google Maps names could not be loaded. Reopen to retry.'),
              for (final day in trip.days) ...[
                const Divider(),
                Text('Day ${day.dayNumber} · ${day.date}', style: const TextStyle(fontWeight: FontWeight.bold)),
                if (day.places.isEmpty) const Text('No planned stops'),
                for (final place in day.places) _sharedTripStop(place, details[place.attractionId]),
              ],
            ]);
          })),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        if (!mine && !_savedSharedMessages.contains(message.messageId)) FilledButton(
          onPressed: _savingSharedTrip ? null : () { Navigator.pop(ctx); _saveSharedTrip(message); },
          child: const Text('Save to My Trips')),
      ],
    ));
  }

  Widget _sharedTripStop(SharedTripPlace place, SharedTripPlaceDetails? detail) {
    final local = place.plannedArrivalUtc?.toUtc().add(const Duration(hours: 5, minutes: 30));
    final time = local == null ? 'Time not set' :
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    final name = detail != null && detail.name.isNotEmpty ? detail.name : place.name;
    final google = place.name == 'Google Maps place reference';
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(google && name == place.name ? 'Google Maps place (name unavailable)' : name,
          style: const TextStyle(fontWeight: FontWeight.w600)),
        Text('$time · ${place.visitMinutes} min visit'),
        if (google) const Text('Google Maps', style: TextStyle(fontSize: 12)),
        if (detail != null) for (final attribution in detail.attributions)
          if (attribution['provider'] is String) TextButton(
            onPressed: attribution['providerUri'] is String ? () => _openTripLink(attribution['providerUri'] as String) : null,
            child: Text(attribution['provider'] as String)),
        if (detail != null && detail.placeId.isNotEmpty) TextButton.icon(
          icon: const Icon(Icons.location_on_outlined), label: const Text('Open in Google Maps'),
          onPressed: () => _openTripLink(Uri.https('www.google.com', '/maps/search/',
              {'api': '1', 'query': name, 'query_place_id': detail.placeId}).toString())),
      ]));
  }

  Future<void> _openTripLink(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return;
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
        _showChatFeedback('Unable to open link.');
      }
    } on Object {
      if (mounted) _showChatFeedback('Unable to open link.');
    }
  }

  Future<void> _handleAttachment(String attachmentType) async {
    if (_live != null && attachmentType == 'Trip Plan') {
      await _shareTripPlan();
      return;
    }
    if (_live != null && attachmentType == 'Contact') {
      await _shareContact();
      return;
    }
    if (_live != null && attachmentType == 'Location') {
      await _shareLocation();
      return;
    }
    if (_live != null &&
        ['Gallery', 'Camera', 'Document'].contains(attachmentType)) {
      await _pickAndSendFile(attachmentType);
      return;
    }

    final description = switch (attachmentType) {
      'Gallery' => 'Select photos from your device gallery.',
      'Camera' => 'Capture a new photo using your device camera.',
      'Document' => 'Select a document from your device.',
      'Location' => 'Share a location with your connection.',
      'Contact' => 'Select a contact to share.',
      _ => '',
    };

    if (description.isEmpty || !mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: SoloColors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            attachmentType,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: SoloColors.text,
            ),
          ),
          content: Text(
            '$description\n\n'
            'This sharing option is not available yet.',
            style: TextStyle(
              fontSize: 15,
              height: 1.4,
              color: SoloColors.textMuted,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF111111),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  Widget _attachmentPanel() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(8, 3, 8, 15),
      decoration: BoxDecoration(
        color: SoloColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E5DC)),
        boxShadow: [
          BoxShadow(
            color: forest.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Close attachments',
              onPressed: () {
                setState(() => _attachmentsOpen = false);
              },
              icon: Icon(
                Icons.close_rounded,
                color: SoloColors.text,
                size: 24,
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final largeText = MediaQuery.textScalerOf(context).scale(12) > 14;

              final columns = constraints.maxWidth >= 360 && !largeText ? 6 : 3;

              final itemWidth = (constraints.maxWidth / columns)
                  .floorToDouble();

              return Wrap(
                alignment: WrapAlignment.center,
                runSpacing: 12,
                children: [
                  _attachmentOption(
                    label: 'Gallery',
                    icon: Icons.photo_library_rounded,
                    background: const Color(0xFFEEDAFF),
                    foreground: const Color(0xFF8900D1),
                    width: itemWidth,
                    onTap: () => _handleAttachment('Gallery'),
                  ),
                  _attachmentOption(
                    label: 'Camera',
                    icon: Icons.camera_alt_rounded,
                    background: const Color(0xFFD5EDFF),
                    foreground: const Color(0xFF0087E5),
                    width: itemWidth,
                    onTap: () => _handleAttachment('Camera'),
                  ),
                  _attachmentOption(
                    label: 'Document',
                    icon: Icons.description_rounded,
                    background: const Color(0xFFFFDADA),
                    foreground: const Color(0xFFEF2424),
                    width: itemWidth,
                    onTap: () => _handleAttachment('Document'),
                  ),
                  _attachmentOption(
                    label: 'Location',
                    icon: Icons.location_on_rounded,
                    background: const Color(0xFFDDF4CB),
                    foreground: const Color(0xFF138800),
                    width: itemWidth,
                    onTap: () => _handleAttachment('Location'),
                  ),
                  _attachmentOption(
                    label: 'Contact',
                    icon: Icons.person_rounded,
                    background: const Color(0xFFFFEBCB),
                    foreground: const Color(0xFFF08400),
                    width: itemWidth,
                    onTap: () => _handleAttachment('Contact'),
                  ),
                  if (_live != null) _attachmentOption(
                    label: 'Trip Plan', icon: Icons.map_rounded,
                    background: const Color(0xFFDDECE3), foreground: forest,
                    width: itemWidth, onTap: () => _handleAttachment('Trip Plan'),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            _live == null ? 'Attachment sharing is not available yet.' : 'Photos up to 5 MB · PDFs up to 10 MB. Location is shared only on confirmation. Contacts and trip plans are shared only on confirmation.',
            textAlign: TextAlign.center,
            style: TextStyle(color: SoloColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _attachmentOption({
    required String label,
    required IconData icon,
    required Color background,
    required Color foreground,
    required double width,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: background,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: foreground, size: 27),
                ),
                const SizedBox(height: 7),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SoloColors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
