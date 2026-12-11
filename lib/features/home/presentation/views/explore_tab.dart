import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../shared/state/loadable.dart';
import '../../../local_lens/infrastructure/local_lens_api_repository.dart';
import '../../../local_lens/presentation/local_lens_view.dart';
import '../../../trip_planning/domain/trip_models.dart';
import '../../application/destination_catalog.dart';
import '../../application/saved_places_store.dart';
import '../../../trip_planning/presentation/live_places_panel.dart';
import '../../../trip_planning/presentation/trip_map.dart';
import '../widgets/destination_photo.dart';
import '../widgets/destination_widgets.dart';

/// Explore: every destination in the server catalogue, filterable by district
/// and searchable by name. Reached from the Explore tab and Home "See All".
final class ExploreTab extends StatefulWidget {
  const ExploreTab({
    super.key,
    required this.catalog,
    required this.saved,
    required this.onOpenDestination,
    this.districtRequest,
    this.localLens,
  });

  final DestinationCatalog catalog;
  final SavedPlacesStore saved;
  final ValueChanged<Destination> onOpenDestination;

  /// A district name chosen elsewhere (Home search); applied when it changes.
  final ValueNotifier<String?>? districtRequest;

  /// When set, Explore offers a "Local Lens" view of local experiences.
  final LocalLensApiRepository? localLens;

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

final class _ExploreTabState extends State<ExploreTab> {
  late final Loadable<List<Destination>> _all = Loadable(widget.catalog.all);
  late final Loadable<List<CatalogueItem>> _districts = Loadable(
    widget.catalog.districts,
  );
  final _query = TextEditingController();
  String? _district;
  bool _showLens = false;

  @override
  void initState() {
    super.initState();
    _all.load();
    _districts.load();
    widget.saved.load();
    widget.districtRequest?.addListener(_applyRequest);
    _applyRequest();
  }

  @override
  void dispose() {
    widget.districtRequest?.removeListener(_applyRequest);
    _all.dispose();
    _districts.dispose();
    _query.dispose();
    super.dispose();
  }

  void _applyRequest() {
    final name = widget.districtRequest?.value;
    if (name == null) return;
    setState(() => _district = name);
    widget.districtRequest?.value = null;
  }

  /// The district to look up on Google when the catalogue has nothing: the one
  /// picked above (with no other search text), or the one typed in the search.
  CatalogueItem? _liveDistrict(String needle) {
    final all = _districts.data ?? const <CatalogueItem>[];
    if (needle.isEmpty) {
      return all.where((d) => d.name == _district).firstOrNull;
    }
    if (needle.length < 3) return null;
    final typed = all
        .where((d) => d.name.toLowerCase().startsWith(needle))
        .firstOrNull;
    return _district == null || typed?.name == _district ? typed : null;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AppText(
              'Explore',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (widget.localLens != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SegmentedButton<bool>(
                key: const Key('explore_mode'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.place_outlined),
                    label: AppText('Destinations'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.local_activity_outlined),
                    label: AppText('Local Lens'),
                  ),
                ],
                selected: {_showLens},
                onSelectionChanged: (value) =>
                    setState(() => _showLens = value.first),
              ),
            ),
          if (_showLens && widget.localLens != null)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: LocalLensView(repository: widget.localLens!),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                key: const Key('explore_search'),
                controller: _query,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hint: AppText('Search destinations'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_query.clear),
                        ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: _districts,
              builder: (context, _) {
                final districts = _districts.data ?? const <CatalogueItem>[];

                return SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          key: const Key('explore_chip_all'),
                          label: const AppText('All'),
                          selected: _district == null,
                          onSelected: (_) => setState(() => _district = null),
                        ),
                      ),
                      for (final d in districts)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            key: Key('explore_chip_${d.id}'),
                            label: Text(d.name),
                            selected: _district == d.name,
                            onSelected: (_) =>
                                setState(() => _district = d.name),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([_all, _districts]),
                builder: (context, _) {
                  final data = _all.data;

                  if (data == null) {
                    if (_all.failure != null) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AppText('Destinations could not load.'),
                            TextButton(
                              key: const Key('explore_retry'),
                              onPressed: _all.load,
                              child: const AppText('Retry'),
                            ),
                          ],
                        ),
                      );
                    }
                    return const Center(child: CircularProgressIndicator());
                  }

                  final needle = _query.text.trim().toLowerCase();
                  final shown = [
                    for (final d in data)
                      if ((_district == null || d.districtName == _district) &&
                          (needle.isEmpty ||
                              d.name.toLowerCase().contains(needle) ||
                              d.districtName.toLowerCase().contains(needle)))
                        d,
                  ];

                  if (shown.isEmpty) {
                    final live = _liveDistrict(needle);
                    final anchor = live == null
                        ? null
                        : TripAnchor.forDistrict(live.name);
                    if (live != null && anchor != null) {
                      return ListView(
                        key: const Key('explore_live'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                        children: [
                          LivePlacesPanel(
                            key: ValueKey('explore_live_${live.id}'),
                            repository: widget.catalog.trips,
                            district: live,
                            origin: anchor,
                            radiusKm: 30,
                            interests: const [],
                            browseOnly: true,
                            isSelected: (_) => false,
                            onToggle: (_) {},
                          ),
                        ],
                      );
                    }
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No destinations match. Try another district or search.',
                          key: Key('explore_empty'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: _all.load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                      itemCount: shown.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) => DestinationCard(
                        destination: shown[index],
                        store: widget.saved,
                        height: 200,
                        onTap: () => widget.onOpenDestination(shown[index]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A destination's detail page: photo, facts from the catalogue, save and plan.
final class DestinationDetailScreen extends StatelessWidget {
  const DestinationDetailScreen({
    super.key,
    required this.destination,
    required this.saved,
    required this.onPlanTrip,
  });

  final Destination destination;
  final SavedPlacesStore saved;
  final VoidCallback onPlanTrip;

  @override
  Widget build(BuildContext context) {
    final attraction = destination.attraction;
    final scheme = Theme.of(context).colorScheme;
    final facts = <(IconData, String)>[
      (Icons.place_outlined, destination.districtName),
      if (attraction.openingHours != null &&
          attraction.openingHours!.isNotEmpty)
        (Icons.schedule, attraction.openingHours!),
      if (attraction.defaultVisitMinutes != null)
        (
          Icons.timer_outlined,
          'Typical visit: ${attraction.defaultVisitMinutes} min',
        ),
    ];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 260,
            flexibleSpace: FlexibleSpaceBar(
              background: DestinationPhoto(
                name: destination.name,
                district: destination.districtName,
                imageUrl: destination.imageUrl,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: SaveHeart(store: saved, destination: destination),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    destination.name,
                    key: const Key('destination_title'),
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  for (final fact in facts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Icon(fact.$1, size: 18, color: scheme.primary),
                          const SizedBox(width: 8),
                          Expanded(child: Text(fact.$2)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    (attraction.description ?? '').trim().isEmpty
                        ? 'No description has been added for this place yet.'
                        : attraction.description!,
                  ),
                  if (attraction.latitude != null &&
                      attraction.longitude != null) ...[
                    const SizedBox(height: 16),
                    TripMap(
                      stops: [
                        MapStop(
                          label: destination.name,
                          latitude: attraction.latitude!,
                          longitude: attraction.longitude!,
                        ),
                      ],
                      height: 200,
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('destination_plan_trip'),
                      onPressed: onPlanTrip,
                      icon: const Icon(Icons.event_note),
                      label: const AppText('Plan a trip'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
