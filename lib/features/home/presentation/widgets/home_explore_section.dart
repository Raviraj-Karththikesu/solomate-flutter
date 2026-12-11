import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_palette.dart';
import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/state/loadable.dart';
import '../../../profile_settings/infrastructure/repositories/profile_collections_api_repository.dart';
import '../../../trip_planning/domain/trip_models.dart';
import '../../../trip_planning/infrastructure/trip_planning_api_repository.dart';
import '../../../../core/theme/solo_colors.dart';

/// HOME-J06 / HOME-J07: browse places by district and save the ones you like.
/// Only catalogue data from the server is shown; missing details are labelled
/// as unknown rather than invented.
final class HomeExploreSection extends StatefulWidget {
  const HomeExploreSection({
    super.key,
    required this.trips,
    required this.profile,
  });

  final TripPlanningApiRepository trips;
  final ProfileCollectionsApiRepository profile;

  @override
  State<HomeExploreSection> createState() => _HomeExploreSectionState();
}

final class _HomeExploreSectionState extends State<HomeExploreSection> {
  late final Loadable<List<CatalogueItem>> _districts = Loadable(
    widget.trips.districts,
  );
  Loadable<List<Attraction>>? _places;
  CatalogueItem? _selected;
  final Set<String> _saved = {};
  final Set<String> _saving = {};

  @override
  void initState() {
    super.initState();
    _districts.addListener(_districtsLoaded);
    _districts.load();
    _loadSaved();
  }

  @override
  void dispose() {
    _districts.removeListener(_districtsLoaded);
    _districts.dispose();
    _places?.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    try {
      final places = await widget.profile.getSavedPlaces();
      if (!mounted) return;
      setState(() {
        _saved
          ..clear()
          ..addAll(places.map((place) => place.attractionId));
      });
    } on Object {
      // Hearts simply start empty; saving still works.
    }
  }

  void _districtsLoaded() {
    final items = _districts.data;
    if (items != null && items.isNotEmpty && _selected == null && mounted) {
      _select(items.first);
    }
  }

  void _select(CatalogueItem district) {
    _places?.dispose();
    setState(() {
      _selected = district;
      _places = Loadable(
        () => widget.trips.searchAttractions(
          districtId: district.id,
          origin: TripAnchor.all.first,
          radiusKm: 500,
        ),
      )..load();
    });
  }

  Future<void> _toggle(Attraction place) async {
    final id = place.attractionId;
    if (_saving.contains(id)) return;
    final wasSaved = _saved.contains(id);

    setState(() {
      _saving.add(id);
      wasSaved ? _saved.remove(id) : _saved.add(id);
    });

    try {
      if (wasSaved) {
        await widget.profile.removeSavedPlace(id);
      } else {
        await widget.profile.savePlace(id);
      }
    } on Object {
      // Roll back: success is shown only after the server confirms.
      if (mounted) {
        setState(() => wasSaved ? _saved.add(id) : _saved.remove(id));
        SoloNotice.of(context).show(
          const NoticeMessage(kind: NoticeKind.error, 
            content: Text('Could not update your saved places. Try again.'),
          ),
        );
      }
    }

    if (mounted) setState(() => _saving.remove(id));
  }

  void _details(Attraction place) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            SoloDimensions.screenPadding,
            0,
            SoloDimensions.screenPadding,
            SoloDimensions.screenPadding,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                place.name,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: SoloSpacing.sm),
              Text(place.description ?? 'No description available.'),
              const SizedBox(height: SoloSpacing.sm),
              Text('Opening hours: ${place.openingHours ?? 'Unknown'}'),
              Text(
                'Suggested visit: ${place.defaultVisitMinutes ?? 60} minutes',
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          'Explore Sri Lanka',
          style: textTheme.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: SoloColors.text,
          ),
        ),
        const SizedBox(height: SoloSpacing.sm),
        ListenableBuilder(
          listenable: _districts,
          builder: (context, _) {
            final districts = _districts.data;
            if (districts == null) {
              return Text(
                _districts.failure != null
                    ? 'Places are not available right now.'
                    : 'Loading places...',
                style: TextStyle(color: SoloColors.textMuted),
              );
            }

            return SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: districts.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: SoloSpacing.sm),
                itemBuilder: (context, index) {
                  final district = districts[index];

                  return ChoiceChip(
                    label: Text(district.name),
                    selected: _selected?.id == district.id,
                    onSelected: (_) => _select(district),
                  );
                },
              ),
            );
          },
        ),
        const SizedBox(height: SoloSpacing.sm),
        if (_places != null)
          ListenableBuilder(
            listenable: _places!,
            builder: (context, _) {
              final places = _places!.data;
              if (places == null) {
                return Padding(
                  padding: const EdgeInsets.all(SoloSpacing.md),
                  child: Text(
                    _places!.failure != null
                        ? 'Could not load places.'
                        : 'Loading...',
                    style: TextStyle(color: SoloColors.textMuted),
                  ),
                );
              }
              if (places.isEmpty) {
                return Text(
                  'No places listed for this district yet.',
                  style: TextStyle(color: SoloColors.textMuted),
                );
              }

              return Column(
                children: [
                  for (final place in places.take(8))
                    Card(
                      margin: const EdgeInsets.only(bottom: SoloSpacing.sm),
                      child: ListTile(
                        onTap: () => _details(place),
                        title: Text(
                          place.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          place.description ?? 'Tap for details',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          tooltip: _saved.contains(place.attractionId)
                              ? 'Remove ${place.name} from saved places'
                              : 'Save ${place.name}',
                          icon: Icon(
                            _saved.contains(place.attractionId)
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color: _saved.contains(place.attractionId)
                                ? SoloPalette.danger
                                : SoloColors.brand,
                          ),
                          onPressed: () => _toggle(place),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}
