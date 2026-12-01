import 'package:flutter/material.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../../../shared/widgets/solo_feedback_widgets.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_map.dart';
import 'trip_wizard_screen.dart';

/// Colours for a trip status chip.
(Color, Color) tripStatusColors(String status) => switch (status) {
  'InProgress' => (SoloPalette.informationSurface, SoloPalette.information),
  'Completed' => (SoloPalette.successSurface, SoloPalette.success),
  'Cancelled' => (SoloPalette.dangerSurface, SoloPalette.danger),
  _ => (SoloPalette.sage, SoloPalette.forest),
};

final class TripStatusChip extends StatelessWidget {
  const TripStatusChip(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = tripStatusColors(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(SoloRadius.pill),
      ),
      child: Text(
        status.isEmpty
            ? 'Unknown'
            : status.replaceAllMapped(
                RegExp(r'(?<=[a-z])(?=[A-Z])'),
                (_) => ' ',
              ),
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// TP-08, TP-09, TP-12, TP-13, TP-14: view, edit and move a saved trip through
/// start / complete / cancel / delete. The server decides what is allowed.
final class TripDetailScreen extends StatefulWidget {
  const TripDetailScreen({
    super.key,
    required this.tripId,
    required this.repository,
  });

  final String tripId;
  final TripPlanningApiRepository repository;

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

final class _TripDetailScreenState extends State<TripDetailScreen> {
  late final Loadable<TripDetails> _trip = Loadable(
    () => widget.repository.trip(widget.tripId),
  );
  bool _busy = false;
  Future<List<MapStop>>? _mapStops;
  String? _mapKey;

  /// Stop coordinates come from the attraction catalogue (saved stops carry none).
  Future<List<MapStop>> _stopsFor(TripDetails trip) {
    final key = '${trip.tripId}:${trip.rowVersion}';
    if (_mapKey == key && _mapStops != null) return _mapStops!;
    _mapKey = key;

    return _mapStops = () async {
      final places = await widget.repository.searchAttractions(
        districtId: trip.districtId,
        origin: TripAnchor.nearest(trip.startLatitude, trip.startLongitude),
        radiusKm: 500,
      );
      final byId = {for (final place in places) place.attractionId: place};
      final stops = <MapStop>[];

      for (final day in trip.days) {
        for (final stop in day.stops) {
          final place = byId[stop.attractionId];
          final lat = place?.latitude;
          final lng = place?.longitude;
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

      return stops;
    }();
  }

  @override
  void dispose() {
    _trip.dispose();
    super.dispose();
  }

  Future<void> _run(
    String confirmTitle,
    String confirmBody,
    Future<void> Function() action, {
    bool leaveAfter = false,
    String? success,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(confirmTitle),
        content: Text(confirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    String? message;

    try {
      await action();
      message = success;
    } on Object catch (error) {
      message = _explain(failureOf(error));
      leaveAfter = false;
    }

    if (!mounted) return;
    setState(() => _busy = false);

    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    if (leaveAfter) {
      Navigator.of(context).pop();
    } else {
      await _trip.load();
    }
  }

  String _explain(ApiFailure failure) {
    return switch (failure.kind) {
      ApiErrorKind.conflict => 'This is not allowed for the trip right now (it may have changed, or this action is not available yet).',
      ApiErrorKind.notFound => 'This trip no longer exists.',
      _ => failure.userMessage,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trip')),
      body: SafeArea(
        child: LoadableView<TripDetails>(
          source: _trip,
          loadingMessage: 'Loading trip...',
          builder: (context, trip) => _body(context, trip),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, TripDetails trip) {
    return Column(
      children: [
        Expanded(
          child: DefaultTabController(
            length: trip.days.isEmpty ? 1 : trip.days.length,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(SoloDimensions.screenPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              trip.title,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          TripStatusChip(trip.status),
                        ],
                      ),
                      const SizedBox(height: SoloSpacing.xs),
                      Text(
                        '${trip.districtName} - ${formatDay(trip.startDate)} to ${formatDay(trip.endDate)}',
                      ),
                      if (trip.startName.trim().isNotEmpty ||
                          trip.destinationName.trim().isNotEmpty)
                        Text(
                          '${trip.startName} to ${trip.destinationName}'.trim(),
                        ),
                      const SizedBox(height: SoloSpacing.sm),
                      Wrap(
                        spacing: SoloSpacing.sm,
                        children: [
                          Chip(label: Text('${trip.totalStops} stops')),
                          // Route totals are shown only when the server has them; a saved
                          // trip carries none until a route is calculated.
                          if (trip.totalDistanceMeters != null)
                            Chip(
                              label: Text(
                                formatDistance(trip.totalDistanceMeters),
                              ),
                            ),
                          if (trip.totalTravelDurationSeconds != null)
                            Chip(
                              label: Text(
                                formatDuration(trip.totalTravelDurationSeconds),
                              ),
                            ),
                        ],
                      ),
                      for (final warning in trip.warnings)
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
                _mapCard(context, trip),
                if (trip.days.length > 1)
                  TabBar(
                    isScrollable: true,
                    tabs: [
                      for (final day in trip.days)
                        Tab(text: 'Day ${day.dayNumber}'),
                    ],
                  ),
                Expanded(
                  child: TabBarView(
                    children: trip.days.isEmpty
                        ? const [Center(child: Text('No stops planned.'))]
                        : [for (final day in trip.days) _day(context, day)],
                  ),
                ),
              ],
            ),
          ),
        ),
        _actions(context, trip),
      ],
    );
  }

  Widget _mapCard(BuildContext context, TripDetails trip) {
    return FutureBuilder<List<MapStop>>(
      future: _stopsFor(trip),
      builder: (context, snapshot) {
        final stops = snapshot.data;
        if (stops == null || stops.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            SoloDimensions.screenPadding,
            0,
            SoloDimensions.screenPadding,
            SoloSpacing.sm,
          ),
          child: Stack(
            children: [
              TripMap(stops: stops, height: 170, interactive: false),
              // A real button above the map: a platform-view map swallows taps
              // on anything underneath it.
              Positioned(
                right: 10,
                top: 10,
                child: ActionChip(
                  key: const Key('trip_open_map'),
                  avatar: const Icon(Icons.open_in_full, size: 16),
                  label: const Text('Map view'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TripMapScreen(
                        title: trip.title,
                        stops: stops,
                        summary: [
                          if (trip.totalDistanceMeters != null)
                            formatDistance(trip.totalDistanceMeters),
                          if (trip.totalTravelDurationSeconds != null)
                            formatDuration(trip.totalTravelDurationSeconds),
                        ].join(' - '),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _day(BuildContext context, TripDay day) {
    return ListView(
      padding: const EdgeInsets.all(SoloDimensions.screenPadding),
      children: [
        Text(
          formatDay(day.localDate),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: SoloSpacing.sm),
        if (day.stops.isEmpty) const Text('Free day'),
        for (final stop in day.stops)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: SoloPalette.sage,
                foregroundColor: SoloPalette.forest,
                child: Text('${stop.sortOrder}'),
              ),
              title: Text(stop.attractionName),
              subtitle: Text(
                '${formatClock(stop.arrival)} - ${formatClock(stop.departure)}  (${stop.visitMinutes} min)',
              ),
            ),
          ),
      ],
    );
  }

  Widget _actions(BuildContext context, TripDetails trip) {
    final repository = widget.repository;

    if (trip.isFinished) {
      return Padding(
        padding: const EdgeInsets.all(SoloDimensions.screenPadding),
        child: SoloButton(
          label: 'Delete trip',
          secondary: true,
          isLoading: _busy,
          onPressed: () => _run(
            'Delete this trip?',
            'It will be removed from your trips.',
            () => repository.delete(trip.tripId, trip.rowVersion),
            leaveAfter: true,
            success: 'Trip deleted.',
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(SoloDimensions.screenPadding),
      child: Wrap(
        spacing: SoloSpacing.sm,
        runSpacing: SoloSpacing.sm,
        alignment: WrapAlignment.center,
        children: [
          if (trip.canStart)
            SoloButton(
              label: 'Start trip',
              isLoading: _busy,
              onPressed: () => _run(
                'Start this trip?',
                'It will be marked in progress.',
                () => repository.start(trip.tripId, trip.rowVersion),
                success: 'Trip started.',
              ),
            ),
          if (trip.canComplete)
            SoloButton(
              label: 'Finish trip',
              isLoading: _busy,
              onPressed: () => _run(
                'Finish this trip?',
                'It will be marked completed.',
                () => repository.complete(trip.tripId, trip.rowVersion),
                success: 'Trip completed.',
              ),
            ),
          if (trip.canStart)
            SoloButton(
              label: 'Edit',
              secondary: true,
              onPressed: _busy
                  ? null
                  : () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TripWizardScreen(
                            repository: repository,
                            editing: trip,
                          ),
                        ),
                      );
                      if (mounted) await _trip.load();
                    },
            ),
          SoloButton(
            label: 'Cancel trip',
            secondary: true,
            onPressed: _busy
                ? null
                : () => _run(
                    'Cancel this trip?',
                    'The trip will be cancelled.',
                    () => repository.cancel(trip.tripId, trip.rowVersion),
                    success: 'Trip cancelled.',
                  ),
          ),
        ],
      ),
    );
  }
}
