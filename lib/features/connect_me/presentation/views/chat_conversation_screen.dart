import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'traveler_details_screen.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'shared_trip_screen.dart';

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

import '../../../../shared/widgets/api_image.dart';

import '../../../../app/solo_services_scope.dart';
import '../../../../core/realtime/realtime_connection.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../shared/api/uuid.dart';
import '../../../../core/config/api_config.dart';
import '../../../../core/errors/api_failure.dart';
import '../../../help_me/infrastructure/device_location.dart';
import '../../../trip_planning/domain/trip_models.dart';
import '../../domain/connect_models.dart';
import '../../infrastructure/pdf_opener.dart';
import '../../infrastructure/connect_me_realtime.dart';
import '../connect_me_controller.dart';
import '../widgets/traveler_card.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';
import '../../../../core/theme/solo_colors.dart';

class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({
    super.key,
    required this.traveler,
    this.headerSubtitle,
    this.initialDraft,
  });

  final TravelerCardData traveler;

  /// Replaces the "Online"/"Traveler" line under the name (the support chat uses it).
  final String? headerSubtitle;

  /// Text placed in the message box when the chat opens; the traveler can edit or
  /// clear it before sending (a question about a Local Lens service).
  final String? initialDraft;

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  static Color get forest => SoloColors.brand;
  static Color get cream => SoloColors.background;

  late final _controller = TextEditingController(text: widget.initialDraft);
  final _scrollController = ScrollController();
  final List<
    ({
      String text,
      DateTime createdAt,
      bool mine,
      bool read,
      String kind,
      double? lat,
      double? lng,
      String? phone,
      String? tripTitle,
      String? tripMeta,
      String messageId,
      ChatAttachment? attachment,
    })
  >
  _messages = [];
  final _actionMessages = <String, ChatMessage>{};
  ChatMessage? _replyTo;
  bool _messageActionsOpen = false;
  int _messageRefreshGeneration = 0;

  // Live mode (a signed-in session with a real connection). Without it the
  // screen keeps its local preview behaviour.
  final Map<String, SharedTrip> _sharedTrips = {};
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

      _sharedTrips
        ..clear()
        ..addEntries([
          for (final m in latest)
            if (m.tripShare != null) MapEntry(m.messageId, m.tripShare!),
        ]);

      final mapped = [
        for (final m in latest)
          if (!m.isDeleted)
            (
              text: switch (m.kind) {
                'Location' => m.locationLabel ?? 'Shared location',
                'Contact' => m.contactName ?? 'Shared contact',
                'TripShare' => m.tripShare?.title ?? 'Shared trip plan',
                'Image' => 'Photo',
                'Pdf' =>
                  m.attachments.isEmpty ? 'Document' : m.attachments.first.name,
                _ => m.text ?? 'Message',
              },
              createdAt: m.sentAt,
              mine: m.senderId == live.myUserId,
              read: m.readAt != null,
              kind: m.kind,
              lat: m.latitude,
              lng: m.longitude,
              phone: m.contactPhone,
              tripTitle: m.tripShare?.title,
              tripMeta: m.tripShare == null
                  ? null
                  : '${m.tripShare!.dates} · ${m.tripShare!.placeCount} ${m.tripShare!.placeCount == 1 ? 'place' : 'places'}',
              messageId: m.messageId,
              attachment: m.attachments.isEmpty ? null : m.attachments.first,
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
        _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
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

  void _showChatFeedback(String message, {NoticeKind kind = NoticeKind.info}) {
    if (!mounted) return;

    SoloNotice.of(context)
      ..hide()
      ..show(
        NoticeMessage(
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
                  child: const AppText('Cancel'),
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
              child: const AppText('Cancel'),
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
      _showChatFeedback('Report sent. Thank you for keeping SoloMate safe.', kind: NoticeKind.success);
    } on Object catch (error) {
      _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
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
      _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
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
        _showChatFeedback('Chat cleared for you.', kind: NoticeKind.success);
      } on Object catch (error) {
        _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
      }
      return;
    }

    setState(() {
      _messages.clear();
      _attachmentsOpen = false;
    });

    _showChatFeedback('Local messages cleared.', kind: NoticeKind.success);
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
        _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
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
        createdAt: DateTime.now(),
        mine: true,
        read: false,
        kind: 'Text',
        lat: null,
        lng: null,
        phone: null,
        tripTitle: null,
        tripMeta: null,
        messageId: '',
        attachment: null,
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
      _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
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
        appBar: AppBar(title: const AppText('Chat')),
        body: const Center(
          child: AppText('Chat is unavailable until you are connected.'),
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
                        : apiImage(photo),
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
                        child: AppText(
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
                              _withMessageActions(message.messageId, message.mine,
                                message.mine ? _outgoingMessageBubble(
                                  message.text,
                                  message.createdAt,
                                  live: _live != null,
                                  read: message.read,
                                  card: _cardFor(message),
                                ) : _incomingMessageBubble(
                                  message.text,
                                  message.createdAt,
                                  card: _cardFor(message),
                                )),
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
        _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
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

  Widget _incomingMessageBubble(
    String message,
    DateTime createdAt, {
    Widget? card,
  }) {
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
            card ??
                Text(
                  message,
                  style: const TextStyle(
                    color: Color(0xFF111B21),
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
    Widget? card,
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
            card ??
                Text(
                  message,
                  style: const TextStyle(
                    color: Color(0xFF111B21),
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
          AppText('Forwarded', style: TextStyle(color: forest, fontSize: 11)),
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
          onTap: record.kind == 'Text' ? () => _showMessageActions(record.messageId) : null,
          onLongPress: () => _showMessageActions(record.messageId),
          onSecondaryTap: () => _showMessageActions(record.messageId),
          child: bubble,
        ),
        if (record.editedAt != null)
          Padding(padding: EdgeInsets.only(bottom: 4),
            child: AppText('Edited', style: TextStyle(color: forest, fontSize: 11))),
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
            subtitle: const AppText('Message actions')),
          ListTile(leading: const Icon(Icons.reply), title: const AppText('Reply'),
            onTap: () => Navigator.pop(ctx, 'reply')),
          if (isText) ListTile(leading: const Icon(Icons.copy), title: const AppText('Copy text'),
            onTap: () => Navigator.pop(ctx, 'copy')),
          if (mine && isText && message.version.isNotEmpty)
            ListTile(leading: const Icon(Icons.edit_outlined), title: const AppText('Edit message'),
              onTap: () => Navigator.pop(ctx, 'edit')),
          if (canForward) ListTile(leading: const Icon(Icons.forward), title: const AppText('Forward'),
            onTap: () => Navigator.pop(ctx, 'forward')),
          if (mine) ListTile(leading: const Icon(Icons.info_outline), title: const AppText('Message info'),
            onTap: () => Navigator.pop(ctx, 'info')),
          ListTile(leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const AppText('Delete for me'), onTap: () => Navigator.pop(ctx, 'delete')),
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
          if (mounted) _showChatFeedback('Copied.', kind: NoticeKind.success);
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
            title: const AppText('Delete for me?'),
            content: const AppText('This hides the message only for you. The other traveler can still see it.'),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const AppText('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const AppText('Delete'))]));
          if (!mounted || confirmed != true) return;
          await live.repository.deleteForMe(message.messageId);
          if (!mounted) return;
          if (_replyTo?.messageId == message.messageId) setState(() => _replyTo = null);
          await _refreshMessages();
          if (mounted) _showChatFeedback('Message deleted for you.', kind: NoticeKind.success);
          break;
      }
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
    } finally {
      _messageActionsOpen = false;
    }
  }

  Future<void> _editTextMessage(ChatMessage message) async {
    var text = message.text ?? '';
    final formKey = GlobalKey<FormState>();
    final updated = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const AppText('Edit message'),
      content: Form(key: formKey, child: TextFormField(
        initialValue: text, autofocus: true, minLines: 1, maxLines: 5,
        onChanged: (value) => text = value,
        validator: (value) => (value?.trim().isEmpty ?? true) ? 'Enter a message.' : null,
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const AppText('Cancel')),
        FilledButton(onPressed: () {
          if (formKey.currentState?.validate() ?? false) Navigator.pop(ctx, text.trim());
        }, child: const AppText('Save'))],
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
          const ListTile(title: AppText('Forward to')),
          for (final c in targets) ListTile(leading: const Icon(Icons.person_outline),
            title: Text(c.fullName), onTap: () => Navigator.pop(ctx, c)),
        ])));
    if (!mounted || target == null) return;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Forward to ${target.fullName}?'),
      content: Text(message.kind == 'Location' || message.kind == 'Contact'
          ? 'This shares the original location or contact details with another traveler. Only continue if you have permission to share them.'
          : 'Send a copy of this message to your selected connection?'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const AppText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const AppText('Forward'))]));
    if (!mounted || confirmed != true) return;
    await live.repository.forward(message.messageId, target.connectionId);
    if (mounted) _showChatFeedback('Forwarded to ${target.fullName}.', kind: NoticeKind.success);
  }

  Future<void> _showMessageInfo(ChatMessage message) async {
    String when(DateTime? date) => date == null ? 'Not recorded' : date.toLocal().toString().split('.').first;
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const AppText('Message info'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Sent: ${when(message.sentAt)}'),
        Text('Delivered: ${when(message.deliveredAt)}'),
        Text('Read: ${when(message.readAt)}'),
        if (message.editedAt != null) Text('Edited: ${when(message.editedAt)}'),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const AppText('Close'))]));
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
                                hint: AppText('Type a message'),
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

  /// A card for location and contact messages; null for plain text.
  Widget? _cardFor(
    ({
      String text,
      DateTime createdAt,
      bool mine,
      bool read,
      String kind,
      double? lat,
      double? lng,
      String? phone,
      String? tripTitle,
      String? tripMeta,
      String messageId,
      ChatAttachment? attachment,
    })
    m,
  ) {
    if (m.kind == 'Location' && m.lat != null && m.lng != null) {
      final lat = m.lat!;
      final lng = m.lng!;

      return InkWell(
        key: const Key('chat_location_card'),
        onTap: () => _showPin(lat, lng, m.text),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_on, color: Color(0xFFD93636)),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.text,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF111B21),
                      ),
                    ),
                    Text(
                      '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF53645A),
                      ),
                    ),
                    const AppText(
                      'Tap to view pin',
                      style: TextStyle(fontSize: 12, color: Color(0xFF075C2C)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final attachment = m.attachment;
    if (m.kind == 'Image' && attachment != null) {
      return InkWell(
        key: const Key('chat_image_card'),
        onTap: () => _showImage(attachment),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240, maxHeight: 260),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _AttachmentImage(
              attachmentId: attachment.id,
              fit: BoxFit.cover,
            ),
          ),
        ),
      );
    }

    if (m.kind == 'Pdf' && attachment != null) {
      return InkWell(
        key: const Key('chat_pdf_card'),
        onTap: () => _openPdf(attachment),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFEF2424)),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachment.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF111B21),
                    ),
                  ),
                  Text(
                    'PDF · ${attachment.sizeLabel}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF53645A),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (m.kind == 'TripShare' && m.tripTitle != null) {
      return Column(
        key: const Key('chat_trip_card'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.luggage_outlined, color: Color(0xFF075C2C)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  m.tripTitle!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111B21),
                  ),
                ),
              ),
            ],
          ),
          if (m.tripMeta != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, left: 32),
              child: Text(
                m.tripMeta!,
                style: const TextStyle(fontSize: 12, color: Color(0xFF53645A)),
              ),
            ),
          const SizedBox(height: 6),
          OutlinedButton(
            key: const Key('chat_trip_view'),
            onPressed: () async {
              final trip = _sharedTrips[m.messageId];
              final message = _actionMessages[m.messageId];
              final live = _live;
              if (trip == null || message == null || live == null) return;
              final needsLookup = trip.days.any((day) => day.places.any(
                (place) => place.name == 'Google Maps place reference'));
              final details = needsLookup ? live.repository.sharedTripPlaceDetails(
                message.connectionId, message.sequence) : null;
              final save = await Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (routeContext) => SharedTripScreen(
                    trip: trip,
                    sharedBy: m.mine ? null : widget.traveler.name,
                    placeDetails: details,
                    onSave: m.mine || _savingSharedTrip || _savedSharedMessages.contains(m.messageId)
                        ? null : () => Navigator.of(routeContext).pop(true),
                  ),
                ),
              );
              if (save == true && mounted) await _saveSharedTrip(message);
            },
            child: const AppText('View Plan'),
          ),
        ],
      );
    }

    if (m.kind == 'Contact') {
      final phone = m.phone ?? '';

      return InkWell(
        key: const Key('chat_contact_card'),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: phone));
          _showChatFeedback('Phone number copied', kind: NoticeKind.success);
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.contact_phone_outlined, color: Color(0xFF075C2C)),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.text,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF111B21),
                    ),
                  ),
                  Text(
                    phone,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF53645A),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return null;
  }

  Future<void> _openPdf(ChatAttachment attachment) async {
    final live = _live;
    if (live == null) return;

    try {
      final bytes = await live.repository.downloadAttachment(attachment.id);
      if (!mounted) return;
      final opened = await openPdf(attachment.name, bytes);
      if (!opened) {
        _showChatFeedback('No app on this device can open PDF files.');
      }
    } on Object catch (error) {
      if (!mounted) return;
      _showChatFeedback(
        error is ApiFailure && error.statusCode == 404
            ? 'This document is no longer available.'
            : 'The document could not be opened. Check your connection and try again.',
      );
    }
  }

  void _showImage(ChatAttachment attachment) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: _AttachmentImage(
                attachmentId: attachment.id,
                fit: BoxFit.contain,
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _mimeFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.pdf')) return 'application/pdf';

    return 'image/jpeg';
  }

  String _attachmentProblem(Object error) {
    if (error is ApiFailure) {
      switch (error.statusCode) {
        case 413:
          return 'That file is too large.';
        case 415:
          return 'That file type is not allowed. Use a photo (PNG, JPEG or WebP) or a PDF.';
        case 429:
          return 'Too many unsent files. Send or wait before adding more.';
        case 403:
          return 'You cannot send files in this conversation (the connection may have ended or one of you blocked the other).';
        case 503:
          return 'File sharing is not available right now.';
      }

      return ConnectMeController.explain(error);
    }

    return 'The file could not be sent. Check your connection and try again.';
  }

  /// Gallery, camera and PDF: pick, preview, then upload and send. A cancelled
  /// picker or a denied permission ends quietly with a clear message. If the
  /// upload worked but sending failed, Retry reuses the same upload and message
  /// id, so the other traveler never gets two copies.
  Future<void> _shareFile(String choice) async {
    final live = _live;
    final connectionId = _connectionId;
    if (live == null || connectionId == null) {
      _showChatFeedback('You are not connected with this traveler yet.');
      return;
    }

    Uint8List bytes;
    String name;
    String mime;
    final kind = choice == 'Document' ? 'Pdf' : 'Image';

    try {
      if (choice == 'Document') {
        final picked = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: const ['pdf'],
        );
        if (picked == null) return;
        bytes = await picked.xFile.readAsBytes();
        name = picked.name;
        mime = 'application/pdf';
      } else {
        final picked = await ImagePicker().pickImage(
          source: choice == 'Camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 2048,
          imageQuality: 85,
        );
        if (picked == null) return;
        bytes = await picked.readAsBytes();
        name = picked.name.isEmpty ? 'photo.jpg' : picked.name;
        mime = picked.mimeType ?? _mimeFromName(name);
      }
    } on Object catch (error) {
      if (!mounted) return;
      final text = error.toString().toLowerCase();
      _showChatFeedback(
        text.contains('denied') || text.contains('permission')
            ? 'Permission was denied, so nothing was shared. Allow access in your device settings.'
            : 'The file could not be opened.',
      );
      return;
    }
    if (!mounted) return;

    final clientMessageId = newUuid();
    ChatAttachment? uploaded;
    String? error;
    var sending = false;
    final size = bytes.length >= 1024 * 1024
        ? '${(bytes.length / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '${(bytes.length / 1024).ceil()} KB';

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: Text(kind == 'Pdf' ? 'Send this PDF?' : 'Send this photo?'),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (kind == 'Image')
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  )
                else
                  Row(
                    children: [
                      const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Color(0xFFEF2424),
                        size: 36,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
                Text(
                  '$name · $size',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF53645A),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFD32F2F),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending
                  ? null
                  : () => Navigator.of(dialogContext).pop(false),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              key: const Key('chat_file_send'),
              onPressed: sending
                  ? null
                  : () async {
                      setLocal(() {
                        sending = true;
                        error = null;
                      });
                      try {
                        uploaded ??= await live.repository.uploadAttachment(
                          connectionId: connectionId,
                          kind: kind,
                          bytes: bytes,
                          fileName: name,
                          contentType: mime,
                        );
                        await live.repository.sendAttachment(
                          connectionId: connectionId,
                          kind: kind,
                          attachmentId: uploaded!.id,
                          clientMessageId: clientMessageId,
                        );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(true);
                        }
                      } on Object catch (e) {
                        setLocal(() {
                          sending = false;
                          error = '${_attachmentProblem(e)} Tap Send to retry.';
                        });
                      }
                    },
              child: Text(
                sending ? 'Sending...' : (error == null ? 'Send' : 'Retry'),
              ),
            ),
          ],
        ),
      ),
    );

    if (sent == true && mounted) {
      await _refreshMessages();
      _scrollToEnd();
    }
  }

  /// A fixed pin on a map; it never moves after it was sent.
  Future<void> _showPin(double lat, double lng, String title) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(title),
        content: SizedBox(
          width: 300,
          height: 260,
          child: _PinMap(lat: lat, lng: lng),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const AppText('Close'),
          ),
        ],
      ),
    );
  }

  String _locationProblem(DeviceLocationProblem problem) => switch (problem) {
    DeviceLocationProblem.permissionDenied =>
      'Location permission was denied, so no pin was shared.',
    DeviceLocationProblem.permissionDeniedForever => 'Location is blocked for SoloMate. Allow it in your device settings to share a pin.',
    DeviceLocationProblem.serviceDisabled =>
      'Turn on location services to share a pin.',
    DeviceLocationProblem.timeout =>
      'Your location took too long to find. Try again outdoors.',
    DeviceLocationProblem.unavailable =>
      'Your location is not available right now.',
  };

  String _tripDate(DateTime d) {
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

    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  bool _savingSharedTrip = false;
  final _savedSharedMessages = <String>{};

  Future<void> _saveSharedTrip(ChatMessage message) async {
    final live = _live;
    final trip = message.tripShare;
    if (live == null || trip == null || message.senderId == live.myUserId || _savingSharedTrip || !mounted ||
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
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const AppText('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save trip'))]));
      if (!mounted || confirm != true || _live != live || _connectionId != message.connectionId) return;
      await live.repository.saveSharedTrip(message.connectionId, message.sequence, dateText);
      if (!mounted) return;
      setState(() => _savedSharedMessages.add(message.messageId));
      _showChatFeedback('Trip saved! Open Trip Planning > My Trips to view, edit or start your copy.', kind: NoticeKind.success);
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
    } finally {
      if (mounted) setState(() => _savingSharedTrip = false);
    }
  }

  /// Share Trip Plan: My Trips -> choose a saved trip -> preview -> send.
  /// The server builds the snapshot from the traveler's own trip, so only the
  /// id travels; a retry reuses the same message id (no duplicate card).
  Future<void> _shareTrip() async {
    final live = _live;
    final connectionId = _connectionId;
    if (live == null || connectionId == null) {
      _showChatFeedback('You are not connected with this traveler yet.');
      return;
    }
    final load = live.loadTrips;
    if (load == null) {
      _showChatFeedback('Trip plans cannot be shared in this build.');
      return;
    }

    List<TripListItem> trips;
    try {
      trips = (await load())
          .where(
            (t) => SharedTrip.canShare(t.status),
          )
          .toList();
    } on Object catch (error) {
      if (mounted) _showChatFeedback(ConnectMeController.explain(error), kind: NoticeKind.error);
      return;
    }
    if (!mounted) return;
    if (trips.isEmpty) {
      _showChatFeedback('You have no saved trips to share yet.');
      return;
    }

    final chosen = await showModalBottomSheet<TripListItem>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: AppText(
                  'My Trips',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF073F2C),
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final trip in trips)
                      ListTile(
                        key: Key('share_trip_${trip.tripId}'),
                        leading: const Icon(Icons.luggage_outlined),
                        title: Text(trip.title),
                        subtitle: Text(
                          '${_tripDate(trip.startDate)} to '
                          '${_tripDate(trip.endDate)} · ${trip.totalStops} '
                          '${trip.totalStops == 1 ? 'place' : 'places'}',
                        ),
                        onTap: () => Navigator.of(sheetContext).pop(trip),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;

    final clientMessageId = newUuid();
    String? error;
    var sending = false;

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: const AppText('Share this trip plan?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                chosen.title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${_tripDate(chosen.startDate)} to '
                '${_tripDate(chosen.endDate)}\n${chosen.totalStops} '
                '${chosen.totalStops == 1 ? 'place' : 'places'}',
              ),
              const SizedBox(height: 10),
              const Text(
                'They get a read-only copy of the places and dates. '
                'Your private notes are not shared.',
                style: TextStyle(fontSize: 13, color: Color(0xFF53645A)),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFFD32F2F),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending
                  ? null
                  : () => Navigator.of(dialogContext).pop(false),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              key: const Key('chat_trip_send'),
              onPressed: sending
                  ? null
                  : () async {
                      setLocal(() {
                        sending = true;
                        error = null;
                      });
                      try {
                        await live.repository.sendTripShare(
                          connectionId: connectionId,
                          tripId: chosen.tripId,
                          clientMessageId: clientMessageId,
                        );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(true);
                        }
                      } on Object catch (e) {
                        setLocal(() {
                          sending = false;
                          error =
                              '${ConnectMeController.explain(e)} Tap Send to retry.';
                        });
                      }
                    },
              child: Text(
                sending ? 'Sending...' : (error == null ? 'Send' : 'Retry'),
              ),
            ),
          ],
        ),
      ),
    );

    if (sent == true && mounted) {
      await _refreshMessages();
      _scrollToEnd();
    }
  }

  /// Location attachment: read the position once, preview it, then send it as
  /// a fixed pin. Retrying after a failed send reuses the same message id, so
  /// the server never stores two copies.
  Future<void> _shareLocation() async {
    final live = _live;
    final connectionId = _connectionId;
    if (live == null || connectionId == null) {
      _showChatFeedback('You are not connected with this traveler yet.');
      return;
    }

    final fix = await const GeolocatorLocationProvider().current();
    if (!mounted) return;
    if (!fix.hasFix) {
      _showChatFeedback(_locationProblem(fix.problem!));
      return;
    }

    final lat = fix.latitude!;
    final lng = fix.longitude!;
    final clientMessageId = newUuid();
    String? error;
    var sending = false;

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: const AppText('Share your location'),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 200,
                  child: _PinMap(lat: lat, lng: lng),
                ),
                const SizedBox(height: 10),
                const AppText(
                  'This sends a pin of where you are now. It will not follow you.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF53645A)),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFD32F2F),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending
                  ? null
                  : () => Navigator.of(dialogContext).pop(false),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              key: const Key('chat_location_send'),
              onPressed: sending
                  ? null
                  : () async {
                      setLocal(() {
                        sending = true;
                        error = null;
                      });
                      try {
                        await live.repository.sendLocation(
                          connectionId: connectionId,
                          latitude: lat,
                          longitude: lng,
                          label: 'My location',
                          clientMessageId: clientMessageId,
                        );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(true);
                        }
                      } on Object catch (e) {
                        setLocal(() {
                          sending = false;
                          error =
                              '${ConnectMeController.explain(e)} Tap Send to retry.';
                        });
                      }
                    },
              child: Text(
                sending ? 'Sending...' : (error == null ? 'Send' : 'Retry'),
              ),
            ),
          ],
        ),
      ),
    );

    if (sent == true && mounted) {
      await _refreshMessages();
      _scrollToEnd();
    }
  }

  /// Contact attachment: a name and phone number typed by the sender, sent as
  /// one contact card. Retrying after a failed send reuses the same message id.
  Future<void> _shareContact() async {
    final live = _live;
    final connectionId = _connectionId;
    if (live == null || connectionId == null) {
      _showChatFeedback('You are not connected with this traveler yet.');
      return;
    }

    final name = TextEditingController();
    final phone = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final clientMessageId = newUuid();
    String? error;
    var sending = false;

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: const AppText('Share a contact'),
          content: SizedBox(
            width: 300,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    key: const Key('chat_contact_name'),
                    controller: name,
                    enabled: !sending,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(label: AppText('Name')),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Enter the contact name.'
                        : null,
                  ),
                  TextFormField(
                    key: const Key('chat_contact_phone'),
                    controller: phone,
                    enabled: !sending,
                    maxLength: 32,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      label: AppText('Phone number'),
                      hintText: '+94 77 123 4567',
                    ),
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return 'Enter the phone number.';
                      if (!RegExp(r'^\+?[0-9 ()-]{6,31}$').hasMatch(value)) {
                        return 'Use digits, spaces, ( ) - and an optional +.';
                      }
                      return null;
                    },
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFD32F2F),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending
                  ? null
                  : () => Navigator.of(dialogContext).pop(false),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              key: const Key('chat_contact_send'),
              onPressed: sending
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setLocal(() {
                        sending = true;
                        error = null;
                      });
                      try {
                        await live.repository.sendContact(
                          connectionId: connectionId,
                          displayName: name.text,
                          phoneNumber: phone.text,
                          clientMessageId: clientMessageId,
                        );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(true);
                        }
                      } on Object catch (e) {
                        setLocal(() {
                          sending = false;
                          error =
                              '${ConnectMeController.explain(e)} Tap Send to retry.';
                        });
                      }
                    },
              child: Text(
                sending ? 'Sending...' : (error == null ? 'Send' : 'Retry'),
              ),
            ),
          ],
        ),
      ),
    );

    // The controllers are not disposed here: the dialog's closing animation
    // still reads them, and they hold no listeners or platform resources.
    if (sent == true && mounted) {
      await _refreshMessages();
      _scrollToEnd();
    }
  }

  Future<void> _handleAttachment(String attachmentType) async {
    if (attachmentType == 'Contact' && _live != null) {
      setState(() => _attachmentsOpen = false);
      await _shareContact();
      return;
    }

    if ((attachmentType == 'Gallery' ||
            attachmentType == 'Camera' ||
            attachmentType == 'Document') &&
        _live != null) {
      setState(() => _attachmentsOpen = false);
      await _shareFile(attachmentType);
      return;
    }

    if (attachmentType == 'Trip Plan' && _live != null) {
      setState(() => _attachmentsOpen = false);
      await _shareTrip();
      return;
    }

    if (attachmentType == 'Location' && _live != null) {
      setState(() => _attachmentsOpen = false);
      await _shareLocation();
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
              child: const AppText('Cancel'),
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
                  if (_live != null)
                    _attachmentOption(
                      label: 'Trip Plan',
                      icon: Icons.luggage_rounded,
                      background: const Color(0xFFD9F3EC),
                      foreground: const Color(0xFF00785A),
                      width: itemWidth,
                      onTap: () => _handleAttachment('Trip Plan'),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            _live == null ? 'Attachment sharing is not available yet.' : 'You can share photos, a PDF, your location, a contact and a saved trip plan.',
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

/// A small map with one fixed pin (OpenStreetMap tiles).
class _PinMap extends StatelessWidget {
  const _PinMap({required this.lat, required this.lng});

  final double lat;
  final double lng;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(lat, lng);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: FlutterMap(
        options: MapOptions(
          initialCenter: point,
          initialZoom: 15,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.solomate.solomate_flutter',
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: point,
                width: 40,
                height: 40,
                child: const Icon(
                  Icons.location_on,
                  color: Color(0xFFD93636),
                  size: 40,
                ),
              ),
            ],
          ),
          const RichAttributionWidget(
            attributions: [TextSourceAttribution('OpenStreetMap contributors')],
          ),
        ],
      ),
    );
  }
}

/// A chat photo, fetched with the traveler's session (the server only serves it to
/// the two people in that conversation).
class _AttachmentImage extends StatelessWidget {
  const _AttachmentImage({required this.attachmentId, required this.fit});

  final String attachmentId;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final config = ApiConfig.fromEnvironment();
    final token = context
        .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
        ?.services
        .session
        .accessTokenForRequest();

    if (config == null || token == null) {
      return const SizedBox(
        height: 80,
        child: Center(child: Icon(Icons.image_not_supported_outlined)),
      );
    }

    final url = config.endpoint([
      'v1',
      'connect-me',
      'chat',
      'attachments',
      attachmentId,
    ]);

    return Image.network(
      url.toString(),
      headers: {'Authorization': 'Bearer $token'},
      fit: fit,
      errorBuilder: (context, error, stack) => const SizedBox(
        height: 80,
        child: Center(child: Icon(Icons.broken_image_outlined)),
      ),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
    );
  }
}
