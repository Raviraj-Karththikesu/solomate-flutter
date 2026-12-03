import 'package:flutter/material.dart';

import '../../../app/solo_services_scope.dart';
import '../../local_lens/infrastructure/local_lens_api_repository.dart';
import '../../local_lens/presentation/place_local_lens_section.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/widgets/solo_feedback_widgets.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_map.dart';
import 'trip_draft.dart';
import 'trip_saved_screen.dart';

/// Plan a new trip, or edit a saved one: basics, places, order, route, review.
final class TripWizardScreen extends StatefulWidget {
  const TripWizardScreen({super.key, required this.repository, this.editing});

  final TripPlanningApiRepository repository;
  final TripDetails? editing;

  @override
  State<TripWizardScreen> createState() => _TripWizardScreenState();
}

final class _TripWizardScreenState extends State<TripWizardScreen> {
  static const _stepTitles = [
    'Trip details',
    'Choose places',
    'Order your stops',
    'Route & itinerary',
    'Review & save',
  ];

  late final TripDraft _draft = TripDraft(
    widget.repository,
    editing: widget.editing,
  );
  final _searchController = TextEditingController();
  int _step = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _draft.loadLookups();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    String? problem;

    switch (_step) {
      case 0:
        problem = _draft.basicsError;
      case 1:
        problem = _draft.stopsError;
      case 2:
        problem = _draft.stopsError;
    }

    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _error = null;
      _step++;
    });

    if (_step == 1 && _draft.catalogue.isEmpty) {
      await _draft.loadCatalogue();
    }

    if (_step == 3 && _draft.estimate == null && !_draft.estimating) {
      await _draft.calculate();
    }
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _error = null;
      _step--;
    });
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _draft.startDate != null && _draft.endDate != null
        ? DateTimeRange(start: _draft.startDate!, end: _draft.endDate!)
        : null;

    final range = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      initialDateRange: initial,
      helpText: 'Travel dates (up to ${TripDraft.maxDays} days)',
    );

    if (range != null) _draft.setDates(range.start, range.end);
  }

  Future<void> _save() async {
    final trip = await _draft.save();
    if (!mounted) return;

    if (trip == null) {
      final failure = _draft.saveFailure;
      if (failure != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(_saveMessage(failure))));
      }
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TripSavedScreen(
          trip: trip,
          repository: widget.repository,
          wasEdit: widget.editing != null,
        ),
      ),
    );
  }

  String _saveMessage(ApiFailure failure) {
    if (failure.kind == ApiErrorKind.conflict) {
      return 'This trip changed elsewhere. Close the editor, reopen the trip and try again.';
    }
    if (failure.kind == ApiErrorKind.validation) {
      return 'The server rejected this plan. Check your dates and places.';
    }
    return failure.userMessage;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _draft,
      builder: (context, _) {
        final editing = widget.editing != null;

        return Scaffold(
          appBar: AppBar(
            title: Text(editing ? 'Edit trip' : 'Plan a trip'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(28),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  SoloDimensions.screenPadding,
                  0,
                  SoloDimensions.screenPadding,
                  SoloSpacing.sm,
                ),
                child: Row(
                  children: [
                    Text(
                      'Step ${_step + 1} of ${_stepTitles.length}: ${_stepTitles[_step]}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: (_step + 1) / _stepTitles.length,
                  color: SoloPalette.emerald,
                  backgroundColor: SoloPalette.sage,
                ),
                Expanded(child: _buildStep(context)),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SoloDimensions.screenPadding,
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: SoloPalette.danger),
                    ),
                  ),
                _buildFooter(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFooter() {
    final isLast = _step == _stepTitles.length - 1;
    final onRouteStep = _step == 3;
    final routeBlocked = onRouteStep && !_draft.canSave;

    return Padding(
      padding: const EdgeInsets.all(SoloDimensions.screenPadding),
      child: Row(
        children: [
          Expanded(
            child: SoloButton(
              label: _step == 0 ? 'Cancel' : 'Back',
              secondary: true,
              onPressed: _draft.saving ? null : _back,
            ),
          ),
          const SizedBox(width: SoloSpacing.md),
          Expanded(
            flex: 2,
            child: isLast
                ? SoloButton(
                    label: widget.editing != null
                        ? 'Save changes'
                        : 'Save trip',
                    isLoading: _draft.saving,
                    onPressed: _draft.canSave ? _save : null,
                  )
                : SoloButton(
                    label: 'Continue',
                    onPressed: routeBlocked || _draft.estimating ? null : _next,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(BuildContext context) {
    if (_draft.lookupsLoading && _draft.districts.isEmpty) {
      return const SoloLoadingIndicator(message: 'Loading districts...');
    }

    if (_draft.lookupsFailure != null && _draft.districts.isEmpty) {
      return SoloErrorState(
        failure: _draft.lookupsFailure!,
        onRetry: _draft.loadLookups,
      );
    }

    return switch (_step) {
      0 => _basics(context),
      1 => _places(context),
      2 => _order(context),
      3 => _route(context),
      _ => _review(context),
    };
  }

  // ---- Step 1 ---------------------------------------------------------------

  Widget _basics(BuildContext context) {
    final draft = _draft;

    return ListView(
      padding: const EdgeInsets.all(SoloDimensions.screenPadding),
      children: [
        TextFormField(
          key: const Key('trip_title'),
          initialValue: draft.title,
          maxLength: 150,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Trip name',
            hintText: 'Weekend in Kandy',
          ),
          onChanged: draft.setTitle,
        ),
        const SizedBox(height: SoloSpacing.sm),
        DropdownButtonFormField<String>(
          key: const Key('trip_district'),
          initialValue: draft.district?.id,
          decoration: const InputDecoration(labelText: 'District'),
          items: [
            for (final item in draft.districts)
              DropdownMenuItem(value: item.id, child: Text(item.name)),
          ],
          onChanged: (id) => draft.setDistrict(
            draft.districts.where((item) => item.id == id).firstOrNull,
          ),
        ),
        const SizedBox(height: SoloSpacing.md),
        Text(
          'Interests (optional)',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: SoloSpacing.xs),
        Wrap(
          spacing: SoloSpacing.sm,
          children: [
            for (final interest in draft.interests)
              FilterChip(
                label: Text(interest.name),
                selected: draft.interestIds.contains(interest.id),
                onSelected: (_) => draft.toggleInterest(interest.id),
              ),
          ],
        ),
        const SizedBox(height: SoloSpacing.md),
        OutlinedButton.icon(
          key: const Key('trip_dates'),
          onPressed: _pickDates,
          icon: const Icon(Icons.date_range_outlined),
          label: Text(
            draft.startDate == null || draft.endDate == null
                ? 'Choose travel dates'
                : '${formatDay(draft.startDate!)} - ${formatDay(draft.endDate!)} (${draft.tripDays} day${draft.tripDays == 1 ? '' : 's'})',
          ),
        ),
        const SizedBox(height: SoloSpacing.md),
        DropdownButtonFormField<TripAnchor>(
          initialValue: draft.start,
          decoration: const InputDecoration(
            labelText: 'Starting point',
            helperText: 'Pick the place you will set off from.',
          ),
          items: [
            for (final anchor in TripAnchor.all)
              DropdownMenuItem(value: anchor, child: Text(anchor.name)),
          ],
          onChanged: (value) {
            if (value != null) draft.setStart(value);
          },
        ),
        const SizedBox(height: SoloSpacing.md),
        DropdownButtonFormField<TripAnchor>(
          initialValue: draft.destination,
          decoration: const InputDecoration(labelText: 'Finish at'),
          items: [
            for (final anchor in TripAnchor.all)
              DropdownMenuItem(value: anchor, child: Text(anchor.name)),
          ],
          onChanged: (value) {
            if (value != null) draft.setDestination(value);
          },
        ),
      ],
    );
  }

  // ---- Step 2 ---------------------------------------------------------------

  Widget _places(BuildContext context) {
    final draft = _draft;
    final items = draft.visibleCatalogue;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            SoloDimensions.screenPadding,
            SoloSpacing.md,
            SoloDimensions.screenPadding,
            0,
          ),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText:
                  'Search places in ${draft.district?.name ?? 'this district'}',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Search',
                icon: const Icon(Icons.arrow_forward),
                onPressed: () {
                  draft.setSearch(_searchController.text);
                  draft.loadCatalogue();
                },
              ),
            ),
            onSubmitted: (value) {
              draft.setSearch(value);
              draft.loadCatalogue();
            },
          ),
        ),
        if (draft.interestIds.isNotEmpty)
          SwitchListTile(
            dense: true,
            title: const Text('Show places outside my interests'),
            value: draft.showAllInterests,
            onChanged: draft.setShowAll,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SoloDimensions.screenPadding,
            vertical: SoloSpacing.xs,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${draft.stops.length} place${draft.stops.length == 1 ? '' : 's'} selected',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ),
        Expanded(
          child: draft.catalogueLoading
              ? const SoloLoadingIndicator(message: 'Finding places...')
              : draft.catalogueFailure != null
              ? SoloErrorState(
                  failure: draft.catalogueFailure!,
                  onRetry: draft.loadCatalogue,
                )
              : items.isEmpty
              ? const SoloEmptyState(
                  title: 'No places found',
                  message: 'Try another search, or show places outside your interests.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(SoloDimensions.screenPadding),
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: SoloSpacing.sm),
                  itemBuilder: (context, index) =>
                      _placeCard(context, items[index]),
                ),
        ),
      ],
    );
  }

  Widget _placeCard(BuildContext context, Attraction place) {
    final picked = _draft.isPicked(place);

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => _showPlace(context, place),
        title: Text(
          place.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [
            if (place.distanceKm != null)
              '${place.distanceKm!.toStringAsFixed(0)} km from ${_draft.start.name}',
            if (place.defaultVisitMinutes != null)
              '~${place.defaultVisitMinutes} min visit',
          ].join(' - '),
        ),
        trailing: IconButton(
          tooltip: picked ? 'Remove ${place.name}' : 'Add ${place.name}',
          icon: Icon(
            picked ? Icons.check_circle : Icons.add_circle_outline,
            color: picked ? SoloPalette.emerald : SoloPalette.forest,
          ),
          onPressed: () => _draft.togglePlace(place),
        ),
      ),
    );
  }

  void _showPlace(BuildContext context, Attraction place) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SoloServicesScope>();
    final localLens = scope == null
        ? null
        : LocalLensApiRepository(scope.services.protectedApi);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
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
              // Local Lens content for this same catalogue place; the trip draft
              // is untouched, and the choice below works exactly as before.
              if (localLens != null)
                Flexible(
                  child: SingleChildScrollView(
                    child: PlaceLocalLensSection(
                      repository: localLens,
                      attractionId: place.attractionId,
                    ),
                  ),
                ),
              const SizedBox(height: SoloSpacing.md),
              SizedBox(
                width: double.infinity,
                child: ListenableBuilder(
                  listenable: _draft,
                  builder: (context, _) => SoloButton(
                    label: _draft.isPicked(place)
                        ? 'Remove from trip'
                        : 'Add to trip',
                    onPressed: () {
                      _draft.togglePlace(place);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Step 3 ---------------------------------------------------------------

  Widget _order(BuildContext context) {
    final draft = _draft;

    if (draft.stops.isEmpty) {
      return const SoloEmptyState(
        title: 'No places yet',
        message: 'Go back and add at least one place to visit.',
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.all(SoloDimensions.screenPadding),
      itemCount: draft.stops.length,
      onReorderItem: draft.moveStop,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TripMap(
            key: ValueKey(
              'order-map-${draft.stops.map((s) => s.attraction.attractionId).join(',')}',
            ),
            stops: [
              for (final stop in draft.stops)
                if (stop.attraction.latitude != null &&
                    stop.attraction.longitude != null)
                  MapStop(
                    label: stop.attraction.name,
                    latitude: stop.attraction.latitude!,
                    longitude: stop.attraction.longitude!,
                  ),
            ],
            height: 200,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: SoloSpacing.sm),
            child: Text(
              'Drag to change the order. Your order is kept exactly as you set it.',
            ),
          ),
        ],
      ),
      itemBuilder: (context, index) {
        final stop = draft.stops[index];

        return Card(
          key: ValueKey(stop.attraction.attractionId),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: SoloPalette.sage,
              foregroundColor: SoloPalette.forest,
              child: Text('${index + 1}'),
            ),
            title: Text(stop.attraction.name),
            subtitle: Row(
              children: [
                IconButton(
                  tooltip: 'Shorter visit',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () => draft.adjustMinutes(index, -15),
                ),
                Text('${stop.visitMinutes} min'),
                IconButton(
                  tooltip: 'Longer visit',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () => draft.adjustMinutes(index, 15),
                ),
              ],
            ),
            trailing: IconButton(
              tooltip: 'Remove ${stop.attraction.name}',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => draft.removeStop(index),
            ),
          ),
        );
      },
    );
  }

  // ---- Step 4 ---------------------------------------------------------------

  Widget _route(BuildContext context) {
    final draft = _draft;

    if (draft.estimating) {
      return const SoloLoadingIndicator(message: 'Calculating your route...');
    }

    final failure = draft.estimateFailure;
    if (failure != null) {
      final unavailable =
          failure.kind == ApiErrorKind.server ||
          failure.kind == ApiErrorKind.unavailable;

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SoloDimensions.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.route_outlined,
                size: 48,
                color: SoloPalette.warning,
              ),
              const SizedBox(height: SoloSpacing.md),
              Text(
                unavailable
                    ? 'Route estimates are temporarily unavailable'
                    : 'We could not plan this route',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: SoloSpacing.sm),
              Text(
                unavailable
                    ? 'The trip needs a real route estimate before it can be saved, so nothing has been saved. Try again shortly.'
                    : failure.userMessage,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: SoloSpacing.md),
              SoloButton(label: 'Try again', onPressed: draft.calculate),
            ],
          ),
        ),
      );
    }

    final estimate = draft.estimate;
    if (estimate == null) {
      return Center(
        child: SoloButton(label: 'Calculate route', onPressed: draft.calculate),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(SoloDimensions.screenPadding),
      children: [
        if (!estimate.isAvailable)
          _notice(
            context,
            'Part of this route could not be calculated (${estimate.routeStatus}). A trip can be saved only once the whole route is available.',
          ),
        if (estimate.isConflict) _conflictCard(context, estimate),
        Row(
          children: [
            Expanded(
              child: _statTile(
                'Driving',
                formatDistance(estimate.distanceMeters),
              ),
            ),
            const SizedBox(width: SoloSpacing.sm),
            Expanded(
              child: _statTile(
                'Travel time',
                formatDuration(estimate.durationSeconds),
              ),
            ),
          ],
        ),
        const SizedBox(height: SoloSpacing.md),
        _routeMap(context, estimate),
        const SizedBox(height: SoloSpacing.md),
        for (final day in estimate.days) _dayCard(context, day),
        for (final warning in estimate.warnings) _notice(context, warning),
        if (estimate.calculatedAt != null)
          Text(
            'Calculated ${formatClock(estimate.calculatedAt)} - estimates only, not a booking.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  Widget _routeMap(BuildContext context, RouteEstimate estimate) {
    final stops = <MapStop>[];
    for (final day in estimate.days) {
      for (final stop in day.stops) {
        final match = _draft.stops
            .where((d) => d.attraction.attractionId == stop.attractionId)
            .firstOrNull;
        final lat = match?.attraction.latitude;
        final lng = match?.attraction.longitude;
        if (lat != null && lng != null) {
          stops.add(
            MapStop(
              label: stop.attractionName,
              latitude: lat,
              longitude: lng,
              day: day.dayNumber,
            ),
          );
        }
      }
    }
    if (stops.isEmpty) return const SizedBox.shrink();

    return Stack(
      children: [
        TripMap(
          stops: stops,
          encodedPolyline: estimate.encodedPolyline,
          height: 200,
          interactive: false,
        ),
        Positioned(
          right: 10,
          top: 10,
          child: ActionChip(
            key: const Key('wizard_open_map'),
            avatar: const Icon(Icons.open_in_full, size: 16),
            label: const Text('Map view'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TripMapScreen(
                  title: 'Trip map',
                  stops: stops,
                  encodedPolyline: estimate.encodedPolyline,
                  summary:
                      '${formatDistance(estimate.distanceMeters)} - ${formatDuration(estimate.durationSeconds)}',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _statTile(String label, String value) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: SoloPalette.mutedText)),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  /// The route exists but the visits cannot be scheduled. Says why in plain
  /// words and offers the one action that helps.
  Widget _conflictCard(BuildContext context, RouteEstimate estimate) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      key: const Key('trip_conflict_card'),
      margin: const EdgeInsets.only(bottom: SoloSpacing.md),
      padding: const EdgeInsets.all(SoloSpacing.md),
      decoration: BoxDecoration(
        color: SoloPalette.warningSurface,
        borderRadius: BorderRadius.circular(SoloRadius.md),
        border: Border.all(color: SoloPalette.warning.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule, color: SoloPalette.warning),
              const SizedBox(width: SoloSpacing.sm),
              Expanded(
                child: Text(
                  "This trip doesn't fit in one day",
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: SoloPalette.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: SoloSpacing.sm),
          Text(
            'The drive alone takes about ${formatDuration(estimate.durationSeconds)}, '
            'and trips that need an overnight stay are not available yet. '
            'Choose fewer places, or places closer to where you start.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: SoloSpacing.md),
          SoloButton(
            key: const Key('trip_conflict_change_places'),
            label: 'Choose different places',
            onPressed: () => setState(() => _step = 1),
          ),
        ],
      ),
    );
  }

  Widget _notice(BuildContext context, String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: SoloSpacing.sm),
      padding: const EdgeInsets.all(SoloSpacing.sm),
      decoration: BoxDecoration(
        color: SoloPalette.warningSurface,
        borderRadius: BorderRadius.circular(SoloRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: SoloPalette.warning),
          const SizedBox(width: SoloSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: SoloPalette.warning),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayCard(BuildContext context, ProposedDay day) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Day ${day.dayNumber} - ${formatDay(day.localDate)}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: SoloSpacing.xs),
            if (day.stops.isEmpty) const Text('Free day'),
            for (final stop in day.stops)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.place_outlined,
                  color: SoloPalette.forest,
                ),
                title: Text(stop.attractionName),
                subtitle: Text(
                  '${formatClock(stop.arrival)} - ${formatClock(stop.departure)}  (${stop.visitMinutes} min)',
                ),
              ),
            for (final warning in day.warnings)
              Text(
                warning,
                style: const TextStyle(
                  color: SoloPalette.warning,
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---- Step 5 ---------------------------------------------------------------

  Widget _review(BuildContext context) {
    final draft = _draft;
    final estimate = draft.estimate;

    return ListView(
      padding: const EdgeInsets.all(SoloDimensions.screenPadding),
      children: [
        Text(draft.title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: SoloSpacing.xs),
        Text(
          '${draft.district?.name ?? ''} - ${formatDay(draft.startDate!)} to ${formatDay(draft.endDate!)}',
        ),
        Text('${draft.start.name} to ${draft.destination.name}'),
        const SizedBox(height: SoloSpacing.md),
        if (estimate != null) ...[
          Row(
            children: [
              Expanded(
                child: _statTile(
                  'Driving',
                  formatDistance(estimate.distanceMeters),
                ),
              ),
              const SizedBox(width: SoloSpacing.sm),
              Expanded(
                child: _statTile(
                  'Travel time',
                  formatDuration(estimate.durationSeconds),
                ),
              ),
            ],
          ),
          const SizedBox(height: SoloSpacing.md),
          for (final day in estimate.days) _dayCard(context, day),
        ],
        const SizedBox(height: SoloSpacing.sm),
        const Text(
          'Saving creates your plan only. It is not a booking and nothing is paid.',
        ),
      ],
    );
  }
}
