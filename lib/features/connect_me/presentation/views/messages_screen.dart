import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../shared/widgets/profile_photo_avatar.dart';
import '../../../../shared/widgets/api_image.dart';
import '../../../../core/theme/solo_colors.dart';

Color get _forest => SoloColors.brand;
Color get _ink => SoloColors.text;
Color get _muted => SoloColors.textMuted;
Color get _background => SoloColors.background;

class MessageChatItem {
  const MessageChatItem({
    this.id,
    required this.name,
    required this.photo,
    required this.lastMessage,
    required this.time,
    this.unreadCount = 0,
    this.isVerified = false,
    this.isMuted = false,
    this.isPinned = false,
    this.isArchived = false,
    this.subtitle,
    this.interests,
  });

  /// The traveler's account id for live items; null for preview fixtures.
  final String? id;
  final String name;
  final String photo;
  final String lastMessage;
  final String time;
  final int unreadCount;
  final bool isVerified;
  final bool isMuted;
  final bool isPinned;
  final bool isArchived;
  final String? subtitle;
  final List<String>? interests;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MessageChatItem && id != null && id == other.id);

  @override
  int get hashCode => id?.hashCode ?? identityHashCode(this);
}

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({
    super.key,
    this.chats = const [],
    this.connections = const [],
    this.requests = const [],
    this.sentRequests = const [],
    this.onOpenReceived,
    this.onOpenSent,
    this.onAcceptRequest,
    this.onDeclineRequest,
    this.onCancelRequest,
    this.onOpenChat,
    this.onOpenProfile,
    this.onChatAction,
    this.onOpenArchived,
    this.onOpenBlocked,
  });

  final List<MessageChatItem> chats;
  final List<MessageChatItem> connections;
  final List<MessageChatItem> requests;
  final List<MessageChatItem> sentRequests;

  final ValueChanged<MessageChatItem>? onOpenReceived;
  final ValueChanged<MessageChatItem>? onOpenSent;
  final ValueChanged<MessageChatItem>? onAcceptRequest;
  final ValueChanged<MessageChatItem>? onDeclineRequest;
  final ValueChanged<MessageChatItem>? onCancelRequest;
  final ValueChanged<MessageChatItem>? onOpenChat;
  final ValueChanged<MessageChatItem>? onOpenProfile;

  /// Runs [action] (pin, mute, archive, unread, clear, delete) on the chats
  /// selected in the list. Null in preview mode, which hides the actions.
  final Future<void> Function(String action, List<MessageChatItem> chats)?
  onChatAction;
  final VoidCallback? onOpenArchived;
  final VoidCallback? onOpenBlocked;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _searchController = TextEditingController();
  final Set<MessageChatItem> _selectedChats = {};

  int _selectedTab = 0;
  bool _searchVisible = false;
  bool _mutedOnly = false;
  bool _unreadOnly = false;
  bool _selecting = false;
  int _selectedRequestTab = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MessageChatItem> get _filteredChats {
    final query = _searchController.text.trim().toLowerCase();

    return widget.chats.where((chat) {
      if (_mutedOnly && !chat.isMuted) return false;
      if (_unreadOnly && chat.unreadCount == 0) return false;

      return chat.name.toLowerCase().contains(query) ||
          chat.lastMessage.toLowerCase().contains(query);
    }).toList();
  }

  void _exitSelection() {
    setState(() {
      _selecting = false;
      _selectedChats.clear();
    });
  }

  void _goBack() {
    if (_selecting) {
      _exitSelection();
    } else {
      Navigator.maybePop(context);
    }
  }

  void _selectTab(int index) {
    FocusScope.of(context).unfocus();

    setState(() {
      _selectedTab = index;
      _searchController.clear();
      _searchVisible = false;
      _mutedOnly = false;
      _unreadOnly = false;
      _selecting = false;
      _selectedChats.clear();
    });
  }

  void _toggleSelection(MessageChatItem chat) {
    setState(() {
      if (!_selectedChats.remove(chat)) {
        _selectedChats.add(chat);
      }
    });
  }

  void _handleMenu(String action) {
    switch (action) {
      case 'back':
        _goBack();
        break;

      case 'select':
        setState(() {
          _selecting = true;
          _selectedChats.clear();
        });
        break;

      case 'all':
        setState(() {
          _mutedOnly = false;
          _unreadOnly = false;
        });
        break;

      case 'muted':
        setState(() {
          _mutedOnly = true;
          _unreadOnly = false;
        });
        break;

      case 'archived':
        widget.onOpenArchived?.call();
        break;

      case 'blocked':
        widget.onOpenBlocked?.call();
        break;
    }
  }

  Future<void> _runChatAction(String action) async {
    final run = widget.onChatAction;
    if (run == null || _selectedChats.isEmpty) return;

    final chats = _selectedChats.toList();
    _exitSelection();
    await run(action, chats);
  }

  Widget _header() {
    return ColoredBox(
      color: SoloColors.surface,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: _goBack,
                  icon: const Icon(Icons.arrow_back_rounded),
                  color: _ink,
                  tooltip: 'Back',
                ),
                Expanded(
                  child: Text(
                    _selecting
                        ? (widget.onChatAction != null
                              ? '${_selectedChats.length}'
                              : '${_selectedChats.length} selected')
                        : 'Messages',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_selecting) ...[
                  if (widget.onChatAction != null &&
                      _selectedChats.isNotEmpty) ...[
                    IconButton(
                      onPressed: () => _runChatAction('pin'),
                      icon: const Icon(Icons.push_pin_outlined),
                      color: _forest,
                      tooltip: 'Pin or unpin',
                    ),
                    IconButton(
                      onPressed: () => _runChatAction('mute'),
                      icon: const Icon(Icons.notifications_off_outlined),
                      color: _forest,
                      tooltip: 'Mute or unmute',
                    ),
                    IconButton(
                      onPressed: () => _runChatAction('archive'),
                      icon: const Icon(Icons.archive_outlined),
                      color: _forest,
                      tooltip: 'Archive',
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'More actions',
                      color: SoloColors.surface,
                      icon: Icon(Icons.more_vert, color: _forest),
                      onSelected: _runChatAction,
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'unread',
                          child: AppText('Mark as unread'),
                        ),
                        PopupMenuItem(
                          value: 'clear',
                          child: AppText('Clear chat'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: AppText('Delete chat'),
                        ),
                      ],
                    ),
                  ],
                  IconButton(
                    onPressed: _exitSelection,
                    icon: const Icon(Icons.close),
                    tooltip: 'Cancel selection',
                  ),
                ] else if (_selectedTab == 0) ...[
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _searchVisible = !_searchVisible;

                        if (!_searchVisible) {
                          _searchController.clear();
                        }
                      });
                    },
                    icon: Icon(
                      _searchVisible ? Icons.close : Icons.search_rounded,
                    ),
                    color: _forest,
                    tooltip: 'Search chats',
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More options',
                    color: Colors.white,
                    icon: Icon(Icons.more_vert, color: _forest),
                    onSelected: _handleMenu,
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'back',
                        child: ListTile(
                          leading: Icon(Icons.arrow_back),
                          title: AppText('Back'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'select',
                        child: ListTile(
                          leading: Icon(Icons.checklist_rounded),
                          title: AppText('Select'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'all',
                        child: AppText('All chats'),
                      ),
                      const PopupMenuItem(
                        value: 'muted',
                        child: AppText('Muted chats'),
                      ),
                      if (widget.onOpenArchived != null)
                        const PopupMenuItem(
                          value: 'archived',
                          child: AppText('Archived chats'),
                        ),
                      if (widget.onOpenBlocked != null)
                        const PopupMenuItem(
                          value: 'blocked',
                          child: AppText('Blocked travelers'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (_searchVisible && _selectedTab == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hint: AppText('Search chats'),
                  prefixIcon: Icon(Icons.search, color: _forest),
                  filled: true,
                  fillColor: SoloColors.surfaceMuted,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          _tabBar(),
          if (_selectedTab == 0 && !_selecting)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const AppText('All chats'),
                      selected: !_unreadOnly && !_mutedOnly,
                      onSelected: (_) => setState(() {
                        _unreadOnly = false;
                        _mutedOnly = false;
                      }),
                    ),
                    ChoiceChip(
                      label: const AppText('Unread'),
                      selected: _unreadOnly,
                      onSelected: (_) => setState(() {
                        _unreadOnly = !_unreadOnly;
                        _mutedOnly = false;
                      }),
                    ),
                    ChoiceChip(
                      label: const AppText('Muted chats'),
                      selected: _mutedOnly,
                      onSelected: (_) => setState(() {
                        _mutedOnly = !_mutedOnly;
                        _unreadOnly = false;
                      }),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tabBar() {
    final activeGreen = SoloColors.brand;
    final inactiveGreen = SoloColors.surfaceMuted;
    const badgeGreen = Color(0xFF159447);

    const labels = ['Chats', 'My Connections', 'Requests'];

    final counts = [
      widget.chats.fold<int>(0, (total, chat) => total + chat.unreadCount),
      widget.connections.length,
      widget.requests.length,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List.generate(labels.length, (index) {
            final selected = _selectedTab == index;
            final count = counts[index];

            return Expanded(
              flex: index == 1 ? 5 : 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Material(
                  color: selected ? activeGreen : inactiveGreen,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _selectTab(index),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              labels[index],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: selected ? Colors.white : _ink,
                              ),
                            ),
                          ),
                          if (count > 0) ...[
                            const SizedBox(width: 4),
                            Container(
                              width: count > 99
                                  ? 28
                                  : count > 9
                                  ? 22
                                  : 18,
                              height: 18,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: badgeGreen,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                count > 99 ? '99+' : '$count',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _avatar(MessageChatItem chat) {
    return ProfilePhotoAvatar(
      travelerId: chat.id,
      radius: 25,
      backgroundColor: SoloColors.surfaceMuted,
      foregroundImage: chat.id != null && chat.photo.startsWith('/api/')
          ? apiImage(chat.photo)
          : null,
      previewImage: chat.id == null && chat.photo.startsWith('assets/')
          ? AssetImage(chat.photo)
          : null,
      child: Text(
        chat.name.trim().isEmpty
            ? '?'
            : chat.name.trim().characters.first.toUpperCase(),
        style: TextStyle(
          color: _ink,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
    );
  }

  Widget _name(MessageChatItem chat) {
    return Row(
      children: [
        Flexible(
          child: Text(
            chat.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (chat.isVerified) ...[
          const SizedBox(width: 5),
          const Icon(Icons.verified, size: 17, color: Color(0xFF1688F8)),
        ],
      ],
    );
  }

  Widget _chatTile(MessageChatItem chat) {
    final selected = _selectedChats.contains(chat);

    return Material(
      color: selected ? SoloColors.surfaceMuted : SoloColors.surface,
      child: InkWell(
        onTap: () {
          if (_selecting) {
            _toggleSelection(chat);
          } else {
            widget.onOpenChat?.call(chat);
          }
        },
        onLongPress: widget.onChatAction == null
            ? null
            : () {
                setState(() {
                  _selecting = true;
                  _selectedChats.add(chat);
                });
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              if (_selecting)
                Checkbox(
                  value: selected,
                  activeColor: _forest,
                  onChanged: (_) => _toggleSelection(chat),
                ),
              _avatar(chat),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _name(chat),
                    const SizedBox(height: 4),
                    Text(
                      chat.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: chat.unreadCount > 0 ? _ink : _muted,
                        fontSize: 14,
                        fontWeight: chat.unreadCount > 0
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    chat.time,
                    style: TextStyle(
                      color: chat.unreadCount > 0 ? _forest : _muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 9),
                  if (chat.unreadCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _forest,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        chat.unreadCount > 99 ? '99+' : '${chat.unreadCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (chat.isMuted)
                    Icon(
                      Icons.notifications_off_outlined,
                      size: 20,
                      color: _muted,
                    ),
                  if (chat.isPinned)
                    Icon(Icons.push_pin, size: 18, color: _muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState(IconData icon, String title, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: SoloColors.surfaceMuted,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(icon, size: 36, color: _forest),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  IconData _connectionInterestIcon(String interest) {
    final value = interest.toLowerCase();

    if (value.contains('hik') ||
        value.contains('trek') ||
        value.contains('mountain')) {
      return Icons.hiking_rounded;
    }

    if (value.contains('photo')) {
      return Icons.photo_camera_outlined;
    }

    if (value.contains('cycl')) {
      return Icons.directions_bike_rounded;
    }

    if (value.contains('beach')) {
      return Icons.beach_access_outlined;
    }

    if (value.contains('food')) {
      return Icons.restaurant_rounded;
    }

    if (value.contains('culture')) {
      return Icons.account_balance_outlined;
    }

    return Icons.eco_outlined;
  }

  Widget _connectionInterest(String interest) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: SoloColors.surfaceMuted,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_connectionInterestIcon(interest), size: 13, color: _forest),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              interest,
              style: TextStyle(
                fontSize: 11,
                color: _ink,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _connectionCard(MessageChatItem person) {
    final subtitle = person.subtitle?.trim() ?? '';
    final interests = person.interests ?? const <String>[];

    return Card(
      color: SoloColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: SoloColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: widget.onOpenProfile == null
            ? null
            : () => widget.onOpenProfile!(person),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _avatar(person),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _name(person),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 14,
                            color: _muted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: _muted, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (interests.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: interests
                            .take(2)
                            .map(_connectionInterest)
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: widget.onOpenChat == null
                    ? null
                    : () => widget.onOpenChat!(person),
                style: IconButton.styleFrom(
                  backgroundColor: SoloColors.surfaceMuted,
                  foregroundColor: _forest,
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 21),
                tooltip: 'Start Chat',
              ),
              if (widget.onOpenProfile != null || widget.onOpenChat != null)
                PopupMenuButton<String>(
                  color: SoloColors.surface,
                  tooltip: 'Connection options',
                  icon: Icon(Icons.more_vert, size: 21, color: _forest),
                  onSelected: (value) {
                    if (value == 'profile') {
                      widget.onOpenProfile?.call(person);
                    }

                    if (value == 'chat') {
                      widget.onOpenChat?.call(person);
                    }
                  },
                  itemBuilder: (_) => [
                    if (widget.onOpenProfile != null)
                      const PopupMenuItem(
                        value: 'profile',
                        child: ListTile(
                          leading: Icon(Icons.person_outline),
                          title: AppText('View Profile'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    if (widget.onOpenChat != null)
                      const PopupMenuItem(
                        value: 'chat',
                        child: ListTile(
                          leading: Icon(Icons.chat_bubble_outline),
                          title: AppText('Start Chat'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _connectionsContent() {
    final connections = widget.connections;

    if (connections.isEmpty) {
      return _emptyState(
        Icons.groups_outlined,
        'My Connections (0)',
        'Your connections will appear here.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
      itemCount: connections.length + 1,
      separatorBuilder: (_, index) => SizedBox(height: index == 0 ? 8 : 12),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(3, 6, 3, 7),
            child: Text(
              'My Connections (${connections.length})',
              style: TextStyle(
                fontSize: 20,
                color: _ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }

        return _connectionCard(connections[index - 1]);
      },
    );
  }

  Widget _requestTabs() {
    final labels = [
      'Received (${widget.requests.length})',
      'Sent (${widget.sentRequests.length})',
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: SoloColors.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: List.generate(2, (index) {
          final selected = _selectedRequestTab == index;

          return Expanded(
            child: Material(
              color: selected ? _forest : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  setState(() {
                    _selectedRequestTab = index;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 6,
                  ),
                  child: Text(
                    labels[index],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected ? Colors.white : _ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _requestCard(MessageChatItem person, {required bool received}) {
    final subtitle = person.subtitle?.trim() ?? '';
    final interests = person.interests ?? const <String>[];
    final open = received ? widget.onOpenReceived : widget.onOpenSent;
    return Card(
      color: SoloColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: SoloColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: open == null ? null : () => open(person),
              child: Row(
                children: [
                  _avatar(person),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _name(person),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: _muted, fontSize: 13),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            received
                                ? 'Connection request'
                                : 'Awaiting response',
                            if (person.time.isNotEmpty) person.time,
                          ].join(' · '),
                          style: TextStyle(color: _muted, fontSize: 12),
                        ),
                        if (received && interests.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            children: interests
                                .take(2)
                                .map(_connectionInterest)
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (open != null) Icon(Icons.chevron_right, color: _muted),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (received)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.onDeclineRequest == null
                          ? null
                          : () => widget.onDeclineRequest!(person),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const AppText('Decline'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: widget.onAcceptRequest == null
                          ? null
                          : () => widget.onAcceptRequest!(person),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const AppText('Accept'),
                    ),
                  ),
                ],
              )
            else
              OutlinedButton(
                onPressed: widget.onCancelRequest == null
                    ? null
                    : () => widget.onCancelRequest!(person),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                child: const AppText('Cancel'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _requestsContent() {
    final received = _selectedRequestTab == 0;

    final requests = received ? widget.requests : widget.sentRequests;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
          child: _requestTabs(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 18, 17, 14),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              received ? 'Connection Requests' : 'Sent Requests',
              style: TextStyle(
                fontSize: 20,
                color: _ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Expanded(
          child: requests.isEmpty
              ? _emptyState(
                  Icons.person_add_alt_1_outlined,
                  received ? 'No received requests' : 'No sent requests',
                  received
                      ? 'New connection requests will appear here.'
                      : 'Your pending sent requests will appear here.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                  itemCount: requests.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      _requestCard(requests[index], received: received),
                ),
        ),
      ],
    );
  }

  Widget _content() {
    if (_selectedTab == 1) return _connectionsContent();
    if (_selectedTab == 2) return _requestsContent();

    final chats = _filteredChats;

    if (chats.isEmpty) {
      return _emptyState(
        Icons.chat_bubble_outline,
        _searchController.text.isNotEmpty
            ? 'No matching chats'
            : _mutedOnly
            ? 'No muted chats'
            : _unreadOnly
            ? 'No unread chats'
            : 'No conversations yet',
        _unreadOnly
            ? 'You are all caught up.'
            : 'Your conversations will appear here.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 10, bottom: 20),
      itemCount: chats.length,
      itemBuilder: (context, index) => _chatTile(chats[index]),
      separatorBuilder: (context, index) => Divider(
        height: 1,
        indent: 91,
        endIndent: 18,
        color: SoloColors.border,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selecting) {
          _exitSelection();
        }
      },
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  _header(),
                  Divider(height: 1, color: SoloColors.border),
                  Expanded(child: _content()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
