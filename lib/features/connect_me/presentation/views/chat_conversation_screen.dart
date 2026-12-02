import 'traveler_details_screen.dart';

import 'package:flutter/material.dart';

import '../widgets/traveler_card.dart';

class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({super.key, required this.traveler});

  final TravelerCardData traveler;

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  static const forest = Color(0xFF073F2C);
  static const cream = Color(0xFFFAF8F1);

  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<({String text, DateTime createdAt})> _messages = [];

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
              style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF111B21),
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
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: Color(0xFF111111),
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                description,
                style: const TextStyle(
                  color: Color(0xFF53645A),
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
                    const Icon(
                      Icons.radio_button_unchecked,
                      color: forest,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        choice,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFF111111),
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
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              color: Color(0xFF111111),
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            message,
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF53645A),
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

    final confirmed = await _confirmChatAction(
      title: 'Report ${widget.traveler.name}?',
      message:
          'Selected reason: $reason. '
          'No report will be submitted in this preview.',
      actionLabel: 'Report',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    _showChatFeedback('Report submission requires backend integration.');
  }

  Future<void> _showBlockDialog() async {
    final confirmed = await _confirmChatAction(
      title: 'Block ${widget.traveler.name}?',
      message:
          'Blocking requires backend integration. '
          'No account will be blocked in this preview.',
      actionLabel: 'Block',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    _showChatFeedback('Blocking requires backend integration.');
  }

  Future<void> _clearChat() async {
    final confirmed = await _confirmChatAction(
      title: 'Clear chat?',
      message: 'Remove all messages from this local preview conversation?',
      actionLabel: 'Clear',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    setState(() {
      _messages.clear();
      _attachmentsOpen = false;
    });

    _showChatFeedback('Local messages cleared.');
  }

  Future<void> _deleteChat() async {
    final confirmed = await _confirmChatAction(
      title: 'Delete chat?',
      message:
          'Clear this local preview conversation and close the screen? '
          'No server conversation will be deleted.',
      actionLabel: 'Delete',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    setState(() {
      _messages.clear();
      _controller.clear();
      _attachmentsOpen = false;
    });

    Navigator.of(context).pop();
  }

  void _openProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            TravelerDetailsScreen(traveler: widget.traveler, isConnected: true),
      ),
    );
  }

  void _sendMessage() {
    final message = _controller.text.trim();

    if (message.isEmpty) return;

    setState(() {
      _messages.add((text: message, createdAt: DateTime.now()));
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

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final traveler = widget.traveler;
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
              icon: const Icon(
                Icons.arrow_back,
                color: Color(0xFF17221C),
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
                  CircleAvatar(
                    radius: 27,
                    backgroundColor: const Color(0xFFE8F3E7),
                    foregroundImage: photo == null || photo.isEmpty
                        ? null
                        : photo.startsWith('assets/')
                        ? AssetImage(photo)
                        : NetworkImage(photo),
                    child: const Icon(Icons.person_rounded, color: forest),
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
                            style: const TextStyle(
                              color: Color(0xFF17221C),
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
                      traveler.isOnline ? 'Online' : 'Traveler',
                      style: const TextStyle(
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
              icon: const Icon(
                Icons.more_vert,
                color: Color(0xFF111B21),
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
                    ? const Center(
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
                              _outgoingMessageBubble(
                                message.text,
                                message.createdAt,
                              ),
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

  void _toggleMute() {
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE5E5DC)),
        ),
        child: Text(
          _messageDateLabel(date),
          style: const TextStyle(
            color: Color(0xFF667781),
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

  Widget _outgoingMessageBubble(String message, DateTime createdAt) {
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
                  style: const TextStyle(
                    color: Color(0xFF667781),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 3),
                const Tooltip(
                  message: 'Added locally - not delivered',
                  child: Icon(
                    Icons.check_rounded,
                    color: Color(0xFF667781),
                    size: 15,
                    semanticLabel: 'Added locally',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
              if (_attachmentsOpen) _attachmentPanel(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 52),
                      decoration: BoxDecoration(
                        color: Colors.white,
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
                            icon: const Icon(
                              Icons.attach_file_rounded,
                              color: Color(0xFF17221C),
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
                              style: const TextStyle(
                                fontSize: 16,
                                color: Color(0xFF17221C),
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

  Future<void> _handleAttachment(String attachmentType) async {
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
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            attachmentType,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Color(0xFF111111),
            ),
          ),
          content: Text(
            '$description\n\n'
            'Attachment sharing is not connected yet.',
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
              color: Color(0xFF53645A),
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
        color: Colors.white,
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
              icon: const Icon(
                Icons.close_rounded,
                color: Color(0xFF111111),
                size: 24,
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final largeText = MediaQuery.textScalerOf(context).scale(12) > 14;

              final columns = constraints.maxWidth >= 320 && !largeText ? 5 : 3;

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
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          const Text(
            'Attachment sharing is not available yet.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF53645A), fontSize: 12),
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
                  style: const TextStyle(
                    color: Color(0xFF111111),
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
