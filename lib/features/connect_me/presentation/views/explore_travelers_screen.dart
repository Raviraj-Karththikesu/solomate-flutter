import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';

import '../../../../shared/widgets/api_image.dart';

import 'package:flutter/services.dart';

import '../../../../shared/widgets/profile_photo_avatar.dart';

import '../connect_me_controller.dart';
import '../near_me_live_screen.dart';
import '../connect_me_messages_page.dart';
import '../widgets/traveler_card.dart';
import 'traveler_details_screen.dart';
import 'trip_match_screen.dart';
import 'near_me_screen.dart';
import 'request_received_screen.dart';

class ExploreTravelersScreen extends StatefulWidget {
  const ExploreTravelersScreen({
    super.key,
    this.previewTravelers = const [],
    this.requireLive = false,
  });

  final List<TravelerCardData> previewTravelers;
  final bool requireLive;

  @override
  State<ExploreTravelersScreen> createState() => _ExploreTravelersScreenState();
}

class _ExploreTravelersScreenState extends State<ExploreTravelersScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  String _selectedFilter = 'All Travelers';

  final Set<TravelerCardData> _readRequests = {};
  final Set<TravelerCardData> _resolvedRequests = {};

  ConnectMeController? get _live => ConnectMeScope.maybeOf(context);

  List<TravelerCardData> get _allTravelers =>
      _live?.travelers ??
      (widget.requireLive ? const <TravelerCardData>[] : widget.previewTravelers);

  List<TravelerCardData> get _incomingRequests {
    final live = _live;

    if (live != null) {
      return [
        for (final request in live.receivedRequests)
          live.cardFor(request.senderId, request.senderName),
      ];
    }

    if (widget.requireLive) return const [];
    return widget.previewTravelers
        .take(1)
        .where((traveler) => !_resolvedRequests.contains(traveler))
        .toList();
  }

  int get _unreadCount => _incomingRequests
      .where((traveler) => !_readRequests.contains(traveler))
      .length;

  Future<void> _openNotifications() async {
    final selected = await showModalBottomSheet<TravelerCardData>(
      context: context,
      backgroundColor: const Color(0xFFFAF8F1),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final requests = _incomingRequests;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppText(
                  'Notifications',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF073F2C),
                  ),
                ),
                const SizedBox(height: 6),
                Text('$_unreadCount unread notifications'),
                const SizedBox(height: 18),
                if (requests.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: AppText('No notifications')),
                  ),
                for (final traveler in requests)
                  Card(
                    color: Colors.white,
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: ProfilePhotoAvatar(
                        travelerId: traveler.id,
                        radius: 24,
                        backgroundColor: const Color(0xFFE8F3E7),
                        previewImage: traveler.photoUrl == null
                            ? null
                            : traveler.photoUrl!.startsWith('assets/')
                            ? AssetImage(traveler.photoUrl!)
                            : apiImage(traveler.photoUrl!),
                        child: const Icon(Icons.person_outline),
                      ),
                      title: Text(
                        traveler.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text('Sent you a connection request'),
                      trailing: _readRequests.contains(traveler)
                          ? const Icon(Icons.chevron_right)
                          : const Icon(
                              Icons.circle,
                              color: Color(0xFF159447),
                              size: 10,
                            ),
                      onTap: () {
                        Navigator.of(sheetContext).pop(traveler);
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || selected == null) return;

    setState(() {
      _readRequests.add(selected);
    });

    final result = await Navigator.of(context).push<bool>(
      connectMeRoute<bool>(
        context,
        (_) => RequestReceivedScreen(traveler: selected),
      ),
    );

    if (!mounted) return;

    if (result != null) {
      setState(() {
        _resolvedRequests.add(selected);
      });
    }
  }

  List<TravelerCardData> get _travelers {
    // Live search is performed by the server across all discovery pages.
    if (_live != null) return _interestFilteredTravelers;
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) {
      return _interestFilteredTravelers;
    }

    return _interestFilteredTravelers.where((traveler) {
      final searchableText = [
        traveler.name,
        traveler.subtitle,
        traveler.tripLabel ?? '',
        ...traveler.interests,
      ].join(' ').toLowerCase();

      return searchableText.contains(query);
    }).toList();
  }

  Set<String> _selectedInterests = <String>{};

  List<TravelerCardData> get _interestFilteredTravelers {
    if (_selectedInterests.isEmpty) {
      return _allTravelers;
    }

    return _allTravelers.where((traveler) {
      return traveler.interests.any(
        (interest) =>
            _selectedInterests.contains(interest.trim().toLowerCase()),
      );
    }).toList();
  }

  Future<void> _applyQuickFilter(String filter) async {
    if (filter == 'Near Me') {
      final live = _live;
      if (live == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in to use Near Me.')),
        );
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NearMeLiveScreen(
          repository: live.repository, myUserId: live.myUserId,
        ),
      ));
      if (mounted) await live.loadPreferences();
      return;
    }

    if (filter == 'All Travelers') {
      setState(() {
        _selectedFilter = filter;
        _selectedInterests = <String>{};
      });
      return;
    }

    if (filter == 'Trip Match' && _live != null) {
      await _openTripMatch();
      return;
    }

    if (filter == 'Near Me' && _live != null) {
      await _openNearMe();
      return;
    }

    if (filter == 'Trip Match' || filter == 'Near Me') {
      await _openAdvancedFilters(initialFilter: filter);
    }
  }

  Future<void> _openTripMatch() async {
    await Navigator.of(context).push<void>(
      connectMeRoute<void>(context, (_) => const TripMatchScreen()),
    );
  }

  Future<void> _openNearMe() async {
    await Navigator.of(context).push<void>(
      connectMeRoute<void>(context, (_) => const NearMeScreen()),
    );
  }

  Future<void> _openAdvancedFilters({String? initialFilter}) async {
    FocusScope.of(context).unfocus();

    final interests = <String, String>{};

    for (final traveler in _allTravelers) {
      for (final interest in traveler.interests) {
        final label = interest.trim();

        if (label.isNotEmpty) {
          interests.putIfAbsent(label.toLowerCase(), () => label);
        }
      }
    }

    final entries = interests.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    final draft = Set<String>.of(_selectedInterests);
    bool draftTripMatch = initialFilter == 'Trip Match';
    bool draftNearMe = initialFilter == 'Near Me';
    bool showDependencyNotice = false;

    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, updateSheet) {
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.8,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD5DED4),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            Icons.filter_alt_outlined,
                            color: Color(0xFF073F2C),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: AppText(
                              'Filter Travelers',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF073F2C),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close filters',
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                            },
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const AppText(
                        'Travel Interests',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF073F2C),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (entries.isEmpty)
                        const AppText('No interests available.')
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry in entries)
                              FilterChip(
                                label: Text(entry.value),
                                selected: draft.contains(entry.key),
                                showCheckmark: false,
                                backgroundColor: const Color(0xFFE8F3E7),
                                selectedColor: const Color(0xFF075C2C),
                                labelStyle: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: draft.contains(entry.key)
                                      ? Colors.white
                                      : const Color(0xFF073F2C),
                                ),
                                onSelected: (selected) {
                                  updateSheet(() {
                                    if (selected) {
                                      draft.add(entry.key);
                                    } else {
                                      draft.remove(entry.key);
                                    }
                                  });
                                },
                              ),
                          ],
                        ),
                      const SizedBox(height: 18),
                      const Divider(),
                      if (_live != null)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.location_on_outlined),
                          title: const AppText('Trip Match'),
                          subtitle: const Text('Choose a saved trip and manage matching consent'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(sheetContext).pop(<String>{'__trip_match__'}),
                        )
                      else
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFF075C2C),
                        secondary: const Icon(
                          Icons.location_on_outlined,
                          color: Color(0xFF073F2C),
                        ),
                        title: const AppText(
                          'Trip Match',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF073F2C),
                          ),
                        ),
                        subtitle: const Text(
                          'Same destination and overlapping dates',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF53645A),
                          ),
                        ),
                        value: draftTripMatch,
                        onChanged: (value) {
                          updateSheet(() {
                            draftTripMatch = value ?? false;
                            showDependencyNotice = false;
                          });
                        },
                      ),
                      if (_live != null)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.my_location_outlined),
                          title: const AppText('Near Me'),
                          subtitle: const Text('Manage approximate area sharing'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(sheetContext).pop(<String>{'__near_me__'}),
                        )
                      else
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFF075C2C),
                        secondary: const Icon(
                          Icons.my_location_outlined,
                          color: Color(0xFF073F2C),
                        ),
                        title: const AppText(
                          'Near Me',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF073F2C),
                          ),
                        ),
                        subtitle: const AppText(
                          'Discover nearby travelers',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF53645A),
                          ),
                        ),
                        value: draftNearMe,
                        onChanged: (value) {
                          updateSheet(() {
                            draftNearMe = value ?? false;
                            showDependencyNotice = false;
                          });
                        },
                      ),
                      if (showDependencyNotice)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'Trip Match and Near Me require connected trip or location data. '
                            'Deselect them to apply interest filters for now.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF53645A),
                              height: 1.4,
                            ),
                          ),
                        ),
                      const Divider(),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF073F2C),
                                side: const BorderSide(
                                  color: Color(0xFF075C2C),
                                ),
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: () {
                                Navigator.of(sheetContext).pop(<String>{});
                              },
                              child: const AppText('Clear Filters'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF075C2C),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: () {
                                if (draftTripMatch || draftNearMe) {
                                  updateSheet(() {
                                    showDependencyNotice = true;
                                  });
                                  return;
                                }

                                Navigator.of(sheetContext)
                                    .pop(Set<String>.of(draft));
                              },
                              child: const AppText('Apply Filters'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;
    if (result.contains('__near_me__')) {
      await _openNearMe();
      return;
    }
    if (result.contains('__trip_match__')) {
      await _openTripMatch();
      return;
    }

    setState(() {
      _selectedInterests = result;
      _selectedFilter = 'All Travelers';
    });
  }

  static const List<String> _filters = [
    'All Travelers',
    'Trip Match',
    'Near Me',
  ];

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.requireLive && _live == null) {
      return const Scaffold(
        body: Center(child: Text('Traveler discovery is unavailable.')),
      );
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5E9),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(
              height: 285,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        image: DecorationImage(
                          image: AssetImage(
                            'assets/images/connect_me/hero_banner.png',
                          ),
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            const Color(0xFF073F2C).withValues(alpha: 0.65),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 85,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              const Color(0xFFFAF8F1).withValues(alpha: 0),
                              const Color(0xFFFAF8F1).withValues(alpha: 0.30),
                              const Color(0xFFFAF8F1),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_live == null)
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 8,
                      left: 16,
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: const Color(0xFF073F2C)
                            .withValues(alpha: 0.48),
                        child: IconButton(
                          tooltip: 'Back',
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                          onPressed: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                          },
                        ),
                      ),
                    ),
                  if (_live != null)
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 8,
                      right: 64,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: const Color(0xFF073F2C)
                                .withValues(alpha: 0.48),
                            child: IconButton(
                              tooltip: 'Messages',
                              icon: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: Colors.white,
                              ),
                              onPressed: () => Navigator.of(context).push<void>(
                                connectMeRoute<void>(
                                  context,
                                  (_) => const ConnectMeMessagesPage(),
                                ),
                              ),
                            ),
                          ),
                          if (_live!.unreadMessages > 0)
                            Positioned(
                              top: -4,
                              right: -4,
                              child: IgnorePointer(
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 19,
                                    minHeight: 19,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD93636),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Text(
                                    _live!.unreadMessages > 99
                                        ? '99+'
                                        : '${_live!.unreadMessages}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 8,
                    right: 16,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: const Color(0xFF073F2C)
                              .withValues(alpha: 0.48),
                          child: IconButton(
                            tooltip: 'Notifications',
                            icon: const Icon(
                              Icons.notifications_none_rounded,
                              color: Colors.white,
                            ),
                            onPressed: _openNotifications,
                          ),
                        ),
                        if (_unreadCount > 0)
                          Positioned(
                            top: -4,
                            right: -4,
                            child: IgnorePointer(
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 19,
                                  minHeight: 19,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD93636),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  _unreadCount > 99 ? '99+' : '$_unreadCount',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 105,
                    bottom: 98,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxWidth < 230;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.groups_outlined,
                                  color: const Color(0xFFFFFEFB),
                                  size: compact ? 23 : 28,
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: AppText(
                                    'Connect Me',
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: const Color(0xFFFFFEFB),
                                      fontSize: compact ? 19 : 23,
                                      fontWeight: FontWeight.w800,
                                      height: 1.1,
                                      shadows: const [
                                        Shadow(
                                          color: Colors.black45,
                                          blurRadius: 5,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Find like-minded travelers,\n'
                              'plan together and explore safely.',
                              maxLines: 3,
                              style: TextStyle(
                                color: const Color(0xFFFFFEFB),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                height: 1.25,
                                shadows: const [
                                  Shadow(color: Colors.black54, blurRadius: 5),
                                ],
                              ),
                            ),
                            const SizedBox(height: 9),
                            SizedBox(
                              width: 88,
                              height: 9,
                              child: CustomPaint(
                                painter: _ConnectMeUnderlinePainter(),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: -6,
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 52,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFEFB),
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(30),
                              child: TextField(
                                controller: _searchController,
                                maxLength: 100,
                                onChanged: (value) {
                                  setState(() {});
                                  _searchDebounce?.cancel();
                                  _searchDebounce = Timer(
                                    const Duration(milliseconds: 350),
                                    () { if (mounted) _live?.search(value); },
                                  );
                                },
                                onSubmitted: (value) {
                                  _searchDebounce?.cancel();
                                  _live?.search(value);
                                },
                                textAlignVertical: TextAlignVertical.center,
                                style: const TextStyle(fontSize: 13),
                                decoration: const InputDecoration(
                                  hint: AppText('Search travelers by name...'),
                                  counterText: '',
                                  hintStyle: TextStyle(fontSize: 13),
                                  prefixIcon: Icon(Icons.search, size: 21),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF8C8),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: IconButton(
                            tooltip: 'Filter travelers',
                            onPressed: _openAdvancedFilters,
                            icon: const Icon(
                              Icons.filter_alt_outlined,
                              color: Color(0xFF073F2C),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final filter in _filters)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Material(
                          color: _selectedFilter == filter
                              ? const Color(0xFF075C2C)
                              : Colors.white,
                          elevation: 2,
                          shadowColor: Colors.black.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(28),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(28),
                            onTap: () => _applyQuickFilter(filter),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    filter == 'All Travelers'
                                        ? Icons.groups_outlined
                                        : filter == 'Trip Match'
                                        ? Icons.location_on_outlined
                                        : Icons.my_location_outlined,
                                    size: 16,
                                    color: _selectedFilter == filter
                                        ? Colors.white
                                        : const Color(0xFF073F2C),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    filter,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _selectedFilter == filter
                                          ? Colors.white
                                          : const Color(0xFF173D2C),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: AppText(
                  'Discover Travelers',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                )),
                if (_live != null)
                  IconButton(
                    tooltip: 'Refresh travelers',
                    onPressed: _live!.loading ? null : _live!.refresh,
                    icon: const Icon(Icons.refresh),
                  ),
              ],
            ),
            if (_live != null) ...[
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    if (_live!.preferences case final prefs?)
                      SwitchListTile(
                        title: const Text('Show my profile in Connect Me'),
                        subtitle: Text(prefs.discoveryEnabled
                            ? 'Eligible travelers can discover your public profile.'
                            : 'Your profile is hidden from discovery.'),
                        value: prefs.discoveryEnabled,
                        onChanged: _live!.savingPreferences || _live!.loadingPreferences
                            ? null : _live!.setDiscoveryEnabled,
                      )
                    else if (_live!.loadingPreferences)
                      const LinearProgressIndicator()
                    else
                      const ListTile(title: Text('Discovery settings unavailable')),
                    if (_live!.preferencesFailure != null)
                      ListTile(
                        title: Text(_live!.preferencesFailure!.userMessage),
                        trailing: TextButton(
                          onPressed: _live!.loadPreferences,
                          child: const AppText('Retry'),
                        ),
                      ),
                  ],
                ),
              ),
              if (_live!.relationsFailure != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Requests and chat could not refresh. '
                      '${_live!.relationsFailure!.userMessage}'),
                ),
              if (_selectedInterests.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text('Interest filters apply to loaded travelers. '
                      'Load more to check additional results.'),
                ),
            ],
            const SizedBox(height: 16),
            if (_travelers.isNotEmpty)
              for (final traveler in _travelers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 0),
                  child: TravelerCard(
                    rating: traveler.rating,
                    reviewCount: traveler.reviewCount,
                    tripLabel: traveler.tripLabel,
                    name: traveler.name,
                    subtitle: traveler.subtitle,
                    interests: traveler.interests,
                    photoUrl: traveler.photoUrl,
                    travelerId: traveler.id,
                    isVerified: traveler.isVerified,
                    onView: () {
                      Navigator.of(context).push(
                        connectMeRoute<void>(
                          context,
                          (_) => TravelerDetailsScreen(traveler: traveler),
                        ),
                      );
                    },
                  ),
                )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.people_outline,
                        size: 48,
                        color: colors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _live == null
                            ? 'Travelers are not available yet.'
                            : _live!.loading
                            ? 'Finding travelers...'
                            : _live!.failure != null
                            ? 'Travelers could not be loaded.'
                            : 'No travelers found.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _live == null
                            ? 'Traveler discovery will appear here when '
                                  'the service is connected.'
                            : _live!.failure != null
                            ? _live!.failure!.userMessage
                            : 'No matching visible travelers on this page. '
                                  'Try another name or filter, or load more if available.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (_live?.failure != null)
                        TextButton(
                          onPressed: _live!.refresh,
                          child: const AppText('Try again'),
                        ),
                    ],
                  ),
                ),
              ),
            if (_live?.hasMoreTravelers == true)
              Padding(
                padding: const EdgeInsets.all(16),
                child: OutlinedButton(
                  onPressed: _live!.loadingMore ? null : _live!.loadMoreTravelers,
                  child: Text(_live!.loadingMore
                      ? 'Loading travelers...' : 'Load more travelers'),
                ),
              ),
            if (_live?.failure != null && _travelers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_live!.failure!.userMessage),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConnectMeUnderlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF9CE600)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(2, size.height * 0.7)
      ..quadraticBezierTo(
        size.width * 0.5,
        0,
        size.width - 2,
        size.height * 0.7,
      );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
