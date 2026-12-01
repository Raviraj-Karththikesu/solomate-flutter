import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shared/widgets/solo_hero_app_bar.dart';

import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../domain/connect_models.dart';
import '../infrastructure/connect_me_api_repository.dart';
import 'chat_inbox_view.dart';
import 'chat_screen.dart';
import 'traveler_profile_screen.dart';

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
          subtitle: 'Find like-minded travelers, plan together and explore safely.',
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failureOf(error).userMessage)));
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
                    ? SoloPalette.sage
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
              hintText: 'Search travelers',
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
        SwitchListTile(
          dense: true,
          title: const Text('Email-verified travelers only'),
          value: _verifiedOnly,
          onChanged: (value) {
            setState(() => _verifiedOnly = value);
            _page.load();
          },
        ),
        Expanded(
          child: LoadableView<TravelerPage>(
            source: _page,
            loadingMessage: 'Finding travelers...',
            isEmpty: (page) => page.travelers.isEmpty,
            emptyTitle: 'No travelers found',
            emptyMessage: 'Travelers appear here when they turn discovery on. Try a different search.',
            builder: (context, page) => ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(SoloDimensions.screenPadding),
              itemCount: page.travelers.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: SoloSpacing.sm),
              itemBuilder: (context, index) => _card(page.travelers[index]),
            ),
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
              CircleAvatar(
                backgroundColor: SoloPalette.sage,
                foregroundColor: SoloPalette.forest,
                child: Text(
                  traveler.fullName.isEmpty
                      ? '?'
                      : traveler.fullName.substring(0, 1).toUpperCase(),
                ),
              ),
              const SizedBox(width: SoloSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      traveler.fullName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    if (traveler.country != null)
                      Text(
                        traveler.country!,
                        style: const TextStyle(color: SoloPalette.mutedText),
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(done)));
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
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
                child: ListTile(
                  title: Text(request.senderName),
                  subtitle: const Text('Wants to connect with you'),
                  trailing: _busyId == request.requestId
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Decline',
                              icon: const Icon(Icons.close),
                              onPressed: () => _act(
                                request,
                                () => repository.decline(request),
                                'Request declined.',
                              ),
                            ),
                            IconButton.filled(
                              tooltip: 'Accept',
                              icon: const Icon(Icons.check),
                              onPressed: () => _act(
                                request,
                                () => repository.accept(request),
                                'Connected with ${request.senderName}. You can chat now.',
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            _section(context, 'Sent'),
            if (sent.isEmpty) const _Hint('You have no pending requests.'),
            for (final request in sent)
              Card(
                child: ListTile(
                  title: Text(request.recipientName),
                  subtitle: const Text('Waiting for a reply'),
                  trailing: TextButton(
                    onPressed: _busyId == request.requestId
                        ? null
                        : () => _act(
                            request,
                            () => repository.cancelRequest(request),
                            'Request cancelled.',
                          ),
                    child: const Text('Cancel'),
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
    child: Text(text, style: const TextStyle(color: SoloPalette.mutedText)),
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
      appBar: AppBar(title: const Text('Blocked travelers')),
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
                    child: const Text('Unblock'),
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
