import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../app/solo_services_scope.dart';
import '../../../core/auth/solo_session_scope.dart';
import '../../../core/errors/api_failure.dart';
import '../../../shared/state/loadable.dart';
import '../../connect_me/infrastructure/connect_me_api_repository.dart';
import '../../connect_me/presentation/chat_screen.dart';
import '../domain/local_lens_models.dart';
import '../infrastructure/local_lens_api_repository.dart';
import 'local_lens_map.dart';
import 'place_local_lens_section.dart';

IconData _iconFor(String slug) => switch (slug) {
  'food' => Icons.restaurant_outlined,
  'local-guide' => Icons.hiking,
  'new-places' => Icons.explore_outlined,
  'festivals-events' => Icons.celebration_outlined,
  'culture-heritage' => Icons.account_balance_outlined,
  'adventure-outdoors' => Icons.terrain,
  _ => Icons.local_activity_outlined,
};

/// Local Lens: experiences offered by approved local businesses (food, guides,
/// new places, festivals...), filtered by the categories the server provides.
final class LocalLensView extends StatefulWidget {
  const LocalLensView({super.key, required this.repository});

  final LocalLensApiRepository repository;

  @override
  State<LocalLensView> createState() => _LocalLensViewState();
}

final class _LocalLensViewState extends State<LocalLensView> {
  late final Loadable<List<LocalLensCategory>> _categories = Loadable(
    widget.repository.categories,
  );
  late final Loadable<LocalLensPage> _page = Loadable(_fetch);
  final _query = TextEditingController();
  String? _category;

  Future<LocalLensPage> _fetch() =>
      widget.repository.listings(categorySlug: _category, search: _query.text);

  @override
  void initState() {
    super.initState();
    _categories.load();
    _page.load();
  }

  @override
  void dispose() {
    _categories.dispose();
    _page.dispose();
    _query.dispose();
    super.dispose();
  }

  void _select(String? slug) {
    setState(() => _category = slug);
    _page.load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            key: const Key('lens_search'),
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _page.load(),
            decoration: InputDecoration(
              hint: AppText('Search food, guides, places, festivals'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Search',
                icon: const Icon(Icons.arrow_forward),
                onPressed: _page.load,
              ),
            ),
          ),
        ),
        ListenableBuilder(
          listenable: _categories,
          builder: (context, _) {
            final categories = _categories.data ?? const <LocalLensCategory>[];

            return SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: const Key('lens_chip_all'),
                      label: const AppText('All'),
                      selected: _category == null,
                      onSelected: (_) => _select(null),
                    ),
                  ),
                  for (final c in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: Key('lens_chip_${c.slug}'),
                        avatar: Icon(_iconFor(c.slug), size: 18),
                        label: Text(c.name),
                        selected: _category == c.slug,
                        onSelected: (_) => _select(c.slug),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: _page,
            builder: (context, _) {
              final page = _page.data;

              if (page == null) {
                if (_page.failure != null) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Local experiences could not load.',
                          key: Key('lens_error'),
                        ),
                        TextButton(
                          key: const Key('lens_retry'),
                          onPressed: _page.load,
                          child: const AppText('Retry'),
                        ),
                      ],
                    ),
                  );
                }
                return const Center(child: CircularProgressIndicator());
              }

              if (page.items.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: AppText(
                      'No local experiences here yet. Try another category or search.',
                      key: Key('lens_empty'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: _page.load,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                  itemCount: page.items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) => _ListingCard(
                    listing: page.items[index],
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            LocalLensDetailScreen(listing: page.items[index]),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

final class _ListingCard extends StatelessWidget {
  const _ListingCard({required this.listing, required this.onTap});

  final LocalLensListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final price = listing.priceLabel;

    return Card(
      key: Key('lens_card_${listing.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (listing.imageMediaId != null)
                SizedBox(
                  width: 64,
                  height: 64,
                  child: LocalLensImage(listing: listing, height: 64),
                )
              else
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    _iconFor(listing.categorySlug),
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${listing.categoryName} - ${listing.businessName}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (listing.locationLabel != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.place_outlined, size: 16),
                          const SizedBox(width: 4),
                          Flexible(child: Text(listing.locationLabel!)),
                        ],
                      ),
                    ],
                    if (price != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        price,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the conversation with a service's business (see [LocalLensDetailScreen]).
typedef ProviderChatStarter = Future<ProviderChatStart> Function(String listingId);

/// Shows the opened conversation; [draft] is pre-filled in the message box.
typedef ProviderChatOpener = Future<void> Function(
  BuildContext context,
  ProviderChatStart chat,
  String draft,
);

/// One experience in full.
final class LocalLensDetailScreen extends StatelessWidget {
  const LocalLensDetailScreen({
    super.key,
    required this.listing,
    this.startChat,
    this.openChat,
  });

  final LocalLensListing listing;

  /// Test seams. By default the chat is started with the signed-in session's API
  /// and opened in the normal Connect Me chat screen.
  final ProviderChatStarter? startChat;
  final ProviderChatOpener? openChat;

  @override
  Widget build(BuildContext context) {
    final price = listing.priceLabel;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(listing.categoryName)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (listing.imageMediaId != null) ...[
            LocalLensImage(listing: listing, height: 200),
            const SizedBox(height: 16),
          ],
          Text(
            listing.title,
            key: const Key('lens_detail_title'),
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text('By ${listing.businessName}', style: textTheme.titleSmall),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: Icon(_iconFor(listing.categorySlug), size: 18),
                label: Text(
                  listing.listingType.isEmpty
                      ? listing.categoryName
                      : listing.listingType,
                ),
              ),
              if (listing.locationLabel != null)
                Chip(
                  avatar: const Icon(Icons.place_outlined, size: 18),
                  label: Text(listing.locationLabel!),
                ),
              if (price != null)
                Chip(
                  avatar: const Icon(Icons.payments_outlined, size: 18),
                  label: Text(price),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            listing.description ?? 'The host has not added a description yet.',
            style: textTheme.bodyLarge,
          ),
          if (listing.latitude != null && listing.longitude != null) ...[
            const SizedBox(height: 20),
            AppText(
              'Location',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            LocalLensMap(listing: listing),
          ],
          const SizedBox(height: 24),
          _ChatWithProvider(
            listing: listing,
            startChat: startChat,
            openChat: openChat,
          ),
        ],
      ),
    );
  }
}

/// "Chat with provider": opens a chat with the business behind the service, using
/// the normal Connect Me chat (text, photos, PDFs and location). Any failure shows a
/// message and leaves the screen as it was.
final class _ChatWithProvider extends StatefulWidget {
  const _ChatWithProvider({
    required this.listing,
    required this.startChat,
    required this.openChat,
  });

  final LocalLensListing listing;
  final ProviderChatStarter? startChat;
  final ProviderChatOpener? openChat;

  @override
  State<_ChatWithProvider> createState() => _ChatWithProviderState();
}

final class _ChatWithProviderState extends State<_ChatWithProvider> {
  bool _opening = false;

  ProviderChatStarter? _starter(BuildContext context) {
    final injected = widget.startChat;
    if (injected != null) return injected;
    final scope =
        context.dependOnInheritedWidgetOfExactType<SoloServicesScope>();
    if (scope == null) return null;
    return LocalLensApiRepository(scope.services.protectedApi).startChat;
  }

  Future<void> _defaultOpen(
    BuildContext context,
    ProviderChatStart chat,
    String draft,
  ) async {
    final scope =
        context.dependOnInheritedWidgetOfExactType<SoloServicesScope>();
    if (scope == null) throw const ApiFailure(ApiErrorKind.unavailable);
    String myUserId;
    try {
      myUserId = SoloSessionScope.of(context).identity?.userId ?? '';
    } on StateError {
      myUserId = '';
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          connectionId: chat.connectionId,
          travelerId: chat.chatUserId,
          title: chat.displayName,
          repository: ConnectMeApiRepository(scope.services.protectedApi),
          myUserId: myUserId,
          initialDraft: draft,
        ),
      ),
    );
  }

  Future<void> _open(ProviderChatStarter start) async {
    if (_opening) return;
    setState(() => _opening = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final chat = await start(widget.listing.id);
      if (!mounted) return;
      final draft =
          'Hi! I\'d like to know more about “${widget.listing.title}”.';
      final open = widget.openChat ?? _defaultOpen;
      await open(context, chat, draft);
    } on ApiFailure catch (failure) {
      messenger?.showSnackBar(SnackBar(content: Text(_message(failure))));
    } on Object {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Chat is not available right now. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  static String _message(ApiFailure failure) => switch (failure.statusCode) {
        404 => 'This service is no longer available for chat.',
        403 => 'You cannot message this provider right now.',
        401 => 'Please sign in again to chat with this provider.',
        _ => 'Chat is not available right now. Please try again.',
      };

  @override
  Widget build(BuildContext context) {
    final start = _starter(context);
    final textTheme = Theme.of(context).textTheme;
    if (start == null) {
      return Text(
        'Contact with local businesses is not available right now.',
        key: const Key('lens_detail_note'),
        style: textTheme.bodySmall,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const Key('lens_chat_button'),
          onPressed: _opening ? null : () => _open(start),
          icon: _opening
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.chat_bubble_outline),
          label: Text(_opening ? 'Opening chat...' : 'Chat with provider'),
        ),
        const SizedBox(height: 8),
        Text(
          'Ask ${widget.listing.businessName} about prices, dates and '
          'bookings. You can share photos, documents and your location.',
          key: const Key('lens_detail_note'),
          style: textTheme.bodySmall,
        ),
      ],
    );
  }
}
