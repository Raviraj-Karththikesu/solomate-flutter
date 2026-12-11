import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';

import '../../../shared/widgets/solo_hero_app_bar.dart';
import 'connect_widgets.dart';

import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../domain/connect_models.dart';
import '../infrastructure/connect_me_api_repository.dart';
import 'chat_inbox_view.dart';
import 'chat_screen.dart';
import 'traveler_profile_screen.dart';
import '../../../core/theme/solo_colors.dart';

/// The Connect Me tab: Discover, Requests and Chats.
final class ConnectMeTab extends StatelessWidget {
  const ConnectMeTab({
    super.key,
    required this.repository,
    required this.myUserId,
  });

  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: soloHeroAppBar(
          title: 'Connect Me',
          subtitle:
              'Find like-minded travelers, plan together and explore safely.',
          actions: [
            IconButton(
              tooltip: 'Blocked travelers',
              icon: const Icon(Icons.block_outlined, color: Colors.white),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _BlockedScreen(repository: repository),
                ),
              ),
            ),
          ],
          bottom: soloHeroTabBar(const [
            Tab(text: 'Discover'),
            Tab(text: 'Requests'),
            Tab(text: 'Chats'),
          ]),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              _DiscoverView(repository: repository, myUserId: myUserId),
              _RequestsView(repository: repository, myUserId: myUserId),
              ChatInboxView(repository: repository, myUserId: myUserId),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Discover -----------------------------------------------------------------

final class _DiscoverView extends StatefulWidget {
  const _DiscoverView({required this.repository, required this.myUserId});

  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  State<_DiscoverView> createState() => _DiscoverViewState();
}

final class _DiscoverViewState extends State<_DiscoverView>
    with AutomaticKeepAliveClientMixin {
  String _search = '';
  bool _verifiedOnly = false;
  String _chip = 'all';
  late final Loadable<TravelerPage> _page = Loadable(_fetch);
  late final Loadable<DiscoveryPreferences> _prefs = Loadable(
    widget.repository.discoveryPreferences,
  );
  bool _savingPrefs = false;

  @override
  bool get wantKeepAlive => true;

  Future<TravelerPage> _fetch() =>
      widget.repository.travelers(search: _search, verifiedOnly: _verifiedOnly);

  @override
  void initState() {
    super.initState();
    _prefs.load();
  }

  @override
  void dispose() {
    _page.dispose();
    _prefs.dispose();
    super.dispose();
  }

  Future<void> _setDiscovery(bool enabled) async {
    final current = _prefs.data;
    if (current == null) return;

    setState(() => _savingPrefs = true);
    try {
      final saved = await widget.repository.setDiscoveryPreferences(
        DiscoveryPreferences(
          discoveryEnabled: enabled,
          showOnlineStatus: current.showOnlineStatus,
          nearMeEnabled: current.nearMeEnabled,
        ),
      );
      _prefs.replace(saved);
    } on Object catch (error) {
      if (mounted) {
        SoloNotice.of(
          context,
        ).show(NoticeMessage(kind: NoticeKind.error, content: Text(failureOf(error).userMessage)));
      }
    }
    if (mounted) setState(() => _savingPrefs = false);
  }

  Future<void> _open(DiscoveredTraveler traveler) async {
    final blocked = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TravelerProfileScreen(
          travelerId: traveler.userId,
          repository: widget.repository,
          myUserId: widget.myUserId,
        ),
      ),
    );
    if (mounted && (blocked ?? true)) await _page.load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Column(
      children: [
        ListenableBuilder(
          listenable: _prefs,
          builder: (context, _) {
            final prefs = _prefs.data;
            if (prefs == null) return const SizedBox.shrink();

            return Container(
              margin: const EdgeInsets.fromLTRB(
                SoloDimensions.screenPadding,
                SoloSpacing.sm,
                SoloDimensions.screenPadding,
                0,
              ),
              decoration: BoxDecoration(
                color: prefs.discoveryEnabled
                    ? SoloColors.surfaceMuted
                    : SoloPalette.warningSurface,
                borderRadius: BorderRadius.circular(SoloRadius.md),
              ),
              child: SwitchListTile(
                dense: true,
                title: Text(
                  prefs.discoveryEnabled
                      ? 'You are visible to other travelers'
                      : 'Others cannot find you yet',
                ),
                subtitle: Text(
                  prefs.discoveryEnabled
                      ? 'Only your approved profile is shown.'
                      : 'Turn on to appear in Connect Me. You need a profile first.',
                ),
                value: prefs.discoveryEnabled,
                onChanged: _savingPrefs ? null : _setDiscovery,
              ),
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            SoloDimensions.screenPadding,
            SoloSpacing.sm,
            SoloDimensions.screenPadding,
            0,
          ),
          child: TextField(
            decoration: InputDecoration(
              hint: AppText('Search travelers'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Search',
                icon: const Icon(Icons.arrow_forward),
                onPressed: _page.load,
              ),
            ),
            textInputAction: TextInputAction.search,
            onChanged: (value) => _search = value,
            onSubmitted: (_) => _page.load(),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: SoloDimensions.screenPadding,
              vertical: 6,
            ),
            children: [
              for (final entry in const [
                ('All Travelers', 'all'),
                ('Trip Match', 'match'),
                ('Verified', 'verified'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('discover_chip_${entry.$2}'),
                    label: Text(entry.$1),
                    selected: _chip == entry.$2,
                    onSelected: (_) {
                      setState(() {
                        _chip = entry.$2;
                        _verifiedOnly = entry.$2 == 'verified';
                      });
                      _page.load();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: LoadableView<TravelerPage>(
            source: _page,
            loadingMessage: 'Finding travelers...',
            isEmpty: (page) => page.travelers.isEmpty,
            emptyTitle: 'No travelers found',
            emptyMessage: 'Travelers appear here when they turn discovery on. Try a different search.',
            builder: (context, page) {
              final shown = _chip == 'match'
                  ? ([
                      for (final t in page.travelers)
                        if ((t.matchPercentage ?? 0) > 0) t,
                    ]..sort(
                      (a, b) => (b.matchPercentage ?? 0).compareTo(
                        a.matchPercentage ?? 0,
                      ),
                    ))
                  : page.travelers;

              if (shown.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: AppText(
                      'No travelers with shared interests yet. Add interests in your profile to see matches.',
                      key: Key('discover_no_match'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              return ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  SoloDimensions.screenPadding,
                  SoloDimensions.screenPadding,
                  SoloDimensions.screenPadding,
                  120,
                ),
                itemCount: shown.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: SoloSpacing.sm),
                itemBuilder: (context, index) => _card(shown[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _card(DiscoveredTraveler traveler) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(SoloRadius.lg),
        onTap: () => _open(traveler),
        child: Padding(
          padding: const EdgeInsets.all(SoloSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TravelerAvatar(
                name: traveler.fullName,
                radius: 28,
                userId: traveler.userId,
              ),
              const SizedBox(width: SoloSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            traveler.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (traveler.emailVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified,
                            size: 16,
                            color: Colors.blue,
                          ),
                        ],
                      ],
                    ),
                    if (traveler.country != null)
                      Text(
                        '${flagFor(traveler.country)} ${traveler.country!}'
                            .trim(),
                        style: TextStyle(color: SoloColors.textMuted),
                      ),
                    const SizedBox(height: SoloSpacing.xs),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final interest in traveler.interests.take(4))
                          Chip(
                            label: Text(interest),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (traveler.matchPercentage != null)
                    Text(
                      '${traveler.matchPercentage}%',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: SoloPalette.emerald,
                      ),
                    ),
                  Text(switch (traveler.connectionStatus) {
                    'Active' => 'Connected',
                    'Pending' => 'Pending',
                    _ => 'Connect',
                  }, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Requests -------------------------------------------------------------------

final class _RequestsView extends StatefulWidget {
  const _RequestsView({required this.repository, required this.myUserId});

  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  State<_RequestsView> createState() => _RequestsViewState();
}

final class _RequestsViewState extends State<_RequestsView>
    with AutomaticKeepAliveClientMixin {
  late final Loadable<List<ConnectionRequest>> _requests = Loadable(
    widget.repository.requests,
  );
  String? _busyId;
  Timer? _refresh;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // New requests arrive while the tab is open; there is no push client yet.
    _refresh = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_requests.isLoading) _requests.load();
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _requests.dispose();
    super.dispose();
  }

  Future<void> _act(
    ConnectionRequest request,
    Future<void> Function() action,
    String done,
  ) async {
    setState(() => _busyId = request.requestId);

    try {
      await action();
      if (mounted) {
        SoloNotice.of(context)
            .show(NoticeMessage(kind: NoticeKind.success, content: Text(done)));
      }
    } on Object catch (error) {
      if (mounted) {
        SoloNotice.of(context).show(
          NoticeMessage(kind: NoticeKind.error, 
            content: Text(
              failureOf(error).kind.name == 'conflict'
                  ? 'This request was already answered or changed.'
                  : failureOf(error).userMessage,
            ),
          ),
        );
      }
    }

    if (mounted) setState(() => _busyId = null);
    await _requests.load();
  }

  Future<void> _accept(ConnectionRequest request) async {
    setState(() => _busyId = request.requestId);
    var accepted = false;

    try {
      await widget.repository.accept(request);
      accepted = true;
    } on Object catch (error) {
      if (mounted) {
        SoloNotice.of(context).show(
          NoticeMessage(kind: NoticeKind.error, 
            content: Text(
              failureOf(error).kind.name == 'conflict'
                  ? 'This request was already answered or changed.'
                  : failureOf(error).userMessage,
            ),
          ),
        );
      }
    }

    if (mounted) setState(() => _busyId = null);
    await _requests.load();
    if (!accepted || !mounted) return;

    final chat = await showAcceptedDialog(context, request.senderName);
    if (!chat || !mounted) return;

    try {
      final connections = await widget.repository.connections();
      final match = connections
          .where((c) => c.travelerId == request.senderId)
          .firstOrNull;
      if (!mounted) return;

      if (match != null) {
        await Navigator.of(context).push(
          chatRoute(
            repository: widget.repository,
            myUserId: widget.myUserId,
            connectionId: match.connectionId,
            travelerId: request.senderId,
            title: request.senderName,
          ),
        );
      }
    } on Object {
      // The Chats tab still lists the new connection.
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final repository = widget.repository;

    return LoadableView<List<ConnectionRequest>>(
      source: _requests,
      loadingMessage: 'Loading requests...',
      isEmpty: (items) => items.isEmpty,
      emptyTitle: 'No requests',
      emptyMessage: 'Requests you send or receive show up here.',
      builder: (context, items) {
        final received = items
            .where((r) => r.isPending && r.recipientId == widget.myUserId)
            .toList();
        final sent = items
            .where((r) => r.isPending && r.senderId == widget.myUserId)
            .toList();
        final history = items.where((r) => !r.isPending).toList();

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(SoloDimensions.screenPadding),
          children: [
            _section(context, 'Received'),
            if (received.isEmpty) const _Hint('No requests waiting for you.'),
            for (final request in received)
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: TravelerAvatar(
                        name: request.senderName,
                        userId: request.senderId,
                      ),
                      title: Text(request.senderName),
                      subtitle: const AppText('Wants to connect with you'),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _busyId == request.requestId
                          ? const SizedBox(
                              height: 40,
                              child: Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    key: Key('decline_${request.requestId}'),
                                    icon: const Icon(Icons.close),
                                    label: const AppText('Decline'),
                                    onPressed: () => _act(
                                      request,
                                      () => repository.decline(request),
                                      'Request declined.',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FilledButton.icon(
                                    key: Key('accept_${request.requestId}'),
                                    icon: const Icon(Icons.check),
                                    label: const AppText('Accept'),
                                    onPressed: () => _accept(request),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            _section(context, 'Sent'),
            if (sent.isEmpty) const _Hint('You have no pending requests.'),
            for (final request in sent)
              Card(
                child: ListTile(
                  leading: TravelerAvatar(
                    name: request.recipientName,
                    userId: request.recipientId,
                  ),
                  title: Text(request.recipientName),
                  subtitle: const AppText('Waiting for a reply'),
                  trailing: TextButton(
                    onPressed: _busyId == request.requestId
                        ? null
                        : () => _act(
                            request,
                            () => repository.cancelRequest(request),
                            'Request cancelled.',
                          ),
                    child: const AppText('Cancel'),
                  ),
                ),
              ),
            if (history.isNotEmpty) ...[
              _section(context, 'History'),
              for (final request in history)
                ListTile(
                  dense: true,
                  title: Text(
                    request.senderId == widget.myUserId
                        ? request.recipientName
                        : request.senderName,
                  ),
                  trailing: Text(request.status),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: SoloSpacing.md, bottom: SoloSpacing.xs),
    child: Text(title, style: Theme.of(context).textTheme.titleSmall),
  );
}

final class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: SoloSpacing.xs),
    child: Text(text, style: TextStyle(color: SoloColors.textMuted)),
  );
}

// ---- Blocked travelers --------------------------------------------------------

final class _BlockedScreen extends StatefulWidget {
  const _BlockedScreen({required this.repository});

  final ConnectMeApiRepository repository;

  @override
  State<_BlockedScreen> createState() => _BlockedScreenState();
}

final class _BlockedScreenState extends State<_BlockedScreen> {
  late final Loadable<List<BlockedTraveler>> _blocked = Loadable(
    widget.repository.blocks,
  );

  @override
  void dispose() {
    _blocked.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('Blocked travelers')),
      body: SafeArea(
        child: LoadableView<List<BlockedTraveler>>(
          source: _blocked,
          isEmpty: (items) => items.isEmpty,
          emptyTitle: 'No blocked travelers',
          emptyMessage:
              'Travelers you block appear here. You can unblock them any time.',
          builder: (context, items) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              for (final item in items)
                ListTile(
                  title: Text(item.fullName),
                  trailing: TextButton(
                    onPressed: () async {
                      await widget.repository.unblock(item.travelerId);
                      if (mounted) await _blocked.load();
                    },
                    child: const AppText('Unblock'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// Exposed so other tabs can open a chat without re-importing the screen.
Route<void> chatRoute({
  required ConnectMeApiRepository repository,
  required String myUserId,
  required String connectionId,
  required String travelerId,
  required String title,
}) => MaterialPageRoute<void>(
  builder: (_) => ChatScreen(
    connectionId: connectionId,
    travelerId: travelerId,
    title: title,
    repository: repository,
    myUserId: myUserId,
  ),
);
