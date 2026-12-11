import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../shared/state/loadable.dart';
import '../../../home/application/saved_places_store.dart';
import '../../domain/trip_models.dart';
import '../../infrastructure/trip_planning_api_repository.dart';
import '../trip_map.dart';
import 'planner_ui.dart';
import 'trip_planner_screen.dart';

/// A saved trip (screen 14 "Start Trip"): the route on a map, the next stop,
/// and the trip lifecycle the server allows (start, complete, cancel, delete).
/// "Navigate" hands the next stop to Google Maps for turn-by-turn directions.
final class TripStartScreen extends StatefulWidget {
  const TripStartScreen({
    super.key,
    required this.tripId,
    required this.repository,
    this.saved,
  });

  final String tripId;
  final TripPlanningApiRepository repository;
  final SavedPlacesStore? saved;

  @override
  State<TripStartScreen> createState() => _TripStartScreenState();
}

final class _TripStartScreenState extends State<TripStartScreen> {
  late final Loadable<TripDetails> _trip = Loadable(
    () => widget.repository.trip(widget.tripId),
  );

  Map<String, Attraction> _places = const {};
  RouteEstimate? _route;
  String? _loadedFor;
  int _step = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _trip
      ..addListener(_changed)
      ..load();
  }

  @override
  void dispose() {
    _trip
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    final trip = _trip.data;
    if (trip != null && _loadedFor != '${trip.tripId}:${trip.rowVersion}') {
      _loadedFor = '${trip.tripId}:${trip.rowVersion}';
      _loadExtras(trip);
    }
  }

  List<TripStop> get _stops =>
      _trip.data?.days.expand((d) => d.stops).toList() ?? const [];

  /// Coordinates (the saved stops carry none) and the driving line.
  Future<void> _loadExtras(TripDetails trip) async {
    final start = TripAnchor.nearest(trip.startLatitude, trip.startLongitude);
    try {
      final places = await widget.repository.searchAttractions(
        districtId: trip.districtId,
        origin: start,
        radiusKm: 500,
      );
      if (!mounted) return;
      setState(() => _places = {for (final p in places) p.attractionId: p});
    } on Object {
      return;
    }

    if (trip.isFinished || _stops.isEmpty) return;
    try {
      final route = await widget.repository.estimate(
        districtId: trip.districtId,
        start: start,
        destination: TripAnchor.nearest(
          trip.destinationLatitude,
          trip.destinationLongitude,
        ),
        startDate: trip.startDate,
        endDate: trip.endDate,
        stops: [
          for (final s in _stops)
            DraftStop(
              _places[s.attractionId] ??
                  Attraction(
                    attractionId: s.attractionId,
                    districtId: trip.districtId,
                    name: s.attractionName,
                  ),
              visitMinutes: s.visitMinutes,
            ),
        ],
      );
      if (mounted) setState(() => _route = route);
    } on Object {
      // The map still shows the stops; the line is drawn straight between them.
    }
  }

  void _say(String message, {NoticeKind kind = NoticeKind.info}) {
    SoloNotice.of(context)
      ..hide()
      ..show(NoticeMessage(kind: kind, content: Text(message)));
  }

  String _explain(Object error) {
    final failure = failureOf(error);
    return switch (failure.kind) {
      ApiErrorKind.conflict => 'The trip changed or this step is not allowed right now. It has been refreshed.',
      ApiErrorKind.notFound => 'This trip no longer exists.',
      _ => failure.userMessage,
    };
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const AppText('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true && mounted;
  }

  Future<void> _lifecycle(
    Future<void> Function(TripDetails trip) action,
    String success, {
    bool leave = false,
  }) async {
    final trip = _trip.data;
    if (trip == null || _busy) return;
    setState(() => _busy = true);
    try {
      await action(trip);
      if (!mounted) return;
      _say(success, kind: NoticeKind.success);
      if (leave) {
        Navigator.of(context).pop();
        return;
      }
    } on Object catch (error) {
      if (mounted) _say(_explain(error), kind: NoticeKind.error);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _trip.load();
  }

  Future<void> _start() async {
    final trip = _trip.data!;
    if (!await _confirm(
      'Start ${trip.title}?',
      'Your trip will be marked as in progress. Directions to the first stop open in Google Maps.',
      'Start trip',
    )) {
      return;
    }
    await _lifecycle(
      (t) => widget.repository.start(t.tripId, t.rowVersion),
      'Trip started. Have a great journey!',
    );
    _step = 0;
    if (mounted && _trip.data?.status == 'InProgress') await _navigate();
  }

  Future<void> _complete() async {
    if (!await _confirm(
      'Finish this trip?',
      'The trip will be marked as completed.',
      'Complete trip',
    )) {
      return;
    }
    await _lifecycle(
      (t) => widget.repository.complete(t.tripId, t.rowVersion),
      'Trip completed. Welcome back!',
    );
  }

  Future<void> _cancel() async {
    if (!await _confirm(
      'Cancel this trip?',
      'The trip stays in My Trips as cancelled and cannot be started again.',
      'Cancel trip',
    )) {
      return;
    }
    await _lifecycle(
      (t) => widget.repository.cancel(t.tripId, t.rowVersion),
      'Trip cancelled.',
    );
  }

  Future<void> _delete() async {
    if (!await _confirm(
      'Delete this trip?',
      'The trip and its itinerary are removed from My Trips. This cannot be undone.',
      'Delete',
    )) {
      return;
    }
    await _lifecycle(
      (t) => widget.repository.delete(t.tripId, t.rowVersion),
      'Trip deleted.',
      leave: true,
    );
  }

  /// Opens turn-by-turn directions to the current stop in Google Maps.
  Future<void> _navigate() async {
    final stops = _stops;
    if (stops.isEmpty) return;
    final stop = stops[_step.clamp(0, stops.length - 1)];
    final place = _places[stop.attractionId];
    final destination = place?.latitude != null && place?.longitude != null
        ? '${place!.latitude},${place.longitude}'
        : Uri.encodeComponent('${stop.attractionName}, Sri Lanka');
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$destination&travelmode=driving',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) _say('Could not open Google Maps on this device.', kind: NoticeKind.error);
  }

  Future<void> _edit() async {
    final trip = _trip.data!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripPlannerScreen(
          repository: widget.repository,
          saved: widget.saved,
          editing: trip,
        ),
      ),
    );
    if (mounted) await _trip.load();
  }

  Future<void> _details() async {
    final trip = _trip.data!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SavedTripItineraryScreen(
          trip: trip,
          places: _places,
          route: _route,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = _trip.data;

    return PlannerScaffold(
      key: const Key('trip_start'),
      title: switch (trip?.status) {
        'InProgress' => 'Trip in Progress',
        'Completed' || 'Cancelled' => 'Your Trip',
        _ => 'Start Trip',
      },
      subtitle: trip?.title,
      onBack: () => Navigator.of(context).maybePop(),
      actions: [
        if (trip != null)
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (v) => v == 'cancel' ? _cancel() : _delete(),
            itemBuilder: (_) => [
              if (!trip.isFinished)
                const PopupMenuItem(
                  value: 'cancel',
                  child: AppText('Cancel trip'),
                ),
              const PopupMenuItem(value: 'delete', child: AppText('Delete trip')),
            ],
          ),
      ],
      footer: trip == null ? null : _footer(trip),
      children: [
        if (trip == null && _trip.failure != null)
          PlannerNotice(
            _explain(_trip.failure!),
            icon: Icons.cloud_off,
            color: Colors.red,
            action: TextButton(
              onPressed: _trip.load,
              child: const AppText('Try again'),
            ),
          )
        else if (trip == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          ..._body(trip),
      ],
    );
  }

  List<MapStop> _mapStops(TripDetails trip) => [
    for (final day in trip.days)
      for (final stop in day.stops)
        if (_places[stop.attractionId]?.latitude != null &&
            _places[stop.attractionId]?.longitude != null)
          MapStop(
            label: stop.attractionName,
            latitude: _places[stop.attractionId]!.latitude!,
            longitude: _places[stop.attractionId]!.longitude!,
            day: day.dayNumber,
          ),
  ];

  List<Widget> _body(TripDetails trip) {
    final stops = _stops;
    final distance = trip.totalDistanceMeters ?? _route?.distanceMeters;
    final driving = trip.totalTravelDurationSeconds ?? _route?.durationSeconds;
    final step = stops.isEmpty ? 0 : _step.clamp(0, stops.length - 1);
    final next = stops.isEmpty ? null : stops[step];
    final nextDay = next == null
        ? null
        : trip.days.firstWhere((d) => d.stops.contains(next));
    final inProgress = trip.status == 'InProgress';

    return [
      Row(
        children: [
          TripStatusChip(trip.status),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${trip.districtName} • ${formatDay(trip.startDate)} – ${formatDay(trip.endDate)}',
              style: const TextStyle(color: PlannerColors.muted),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: TripMap(
          stops: _mapStops(trip),
          encodedPolyline: _route?.encodedPolyline,
          height: 220,
        ),
      ),
      PlannerPanel(
        child: Row(
          children: [
            PlannerStat(
              icon: Icons.place_outlined,
              label: 'Places',
              value: '${trip.totalStops}',
            ),
            PlannerStat(
              icon: Icons.route_outlined,
              label: 'Distance',
              value: distance == null ? '—' : '~ ${formatDistance(distance)}',
            ),
            PlannerStat(
              icon: Icons.schedule,
              label: 'Drive time',
              value: driving == null ? '—' : '~ ${formatDuration(driving)}',
            ),
          ],
        ),
      ),
      if (trip.status == 'Completed')
        const PlannerNotice(
          'This trip is completed. You can still view its itinerary.',
          icon: Icons.verified_outlined,
        )
      else if (trip.status == 'Cancelled')
        const PlannerNotice(
          'This trip was cancelled.',
          icon: Icons.block,
          color: Colors.red,
        )
      else if (next != null) ...[
        PlannerHeading(
          inProgress
              ? 'Next Stop • ${step + 1} of ${stops.length}'
              : 'First Stop',
        ),
        PlannerPlaceRow(
          key: const Key('trip_next_stop'),
          number: step + 1,
          name: next.attractionName,
          district: trip.districtName,
          subtitle:
              'Day ${nextDay?.dayNumber ?? 1} • ${stopTiming(next.arrival, next.departure)}\n'
              'Visit ${visitLabel(next.visitMinutes)}',
          trailing: IconButton(
            tooltip: 'Directions',
            icon: const Icon(Icons.directions, color: PlannerColors.green),
            onPressed: _navigate,
          ),
        ),
      ],
      for (final w in trip.warnings)
        Text(
          '⚠ $w',
          style: const TextStyle(color: Colors.orange, fontSize: 12),
        ),
    ];
  }

  Widget _footer(TripDetails trip) {
    final stops = _stops;
    final last = _step >= stops.length - 1;

    final Widget primary;
    if (trip.canStart) {
      primary = PlannerButton(
        _busy ? 'Starting…' : 'Start Navigation',
        key: const Key('trip_start_navigation'),
        primary: true,
        icon: Icons.navigation,
        onPressed: _busy || stops.isEmpty ? null : _start,
      );
    } else if (trip.canComplete) {
      primary = last
          ? PlannerButton(
              _busy ? 'Saving…' : 'Complete Trip',
              key: const Key('trip_complete'),
              primary: true,
              icon: Icons.flag,
              onPressed: _busy ? null : _complete,
            )
          : PlannerButton(
              'Arrived • Next Stop',
              key: const Key('trip_next'),
              primary: true,
              icon: Icons.navigation,
              onPressed: () async {
                setState(() => _step++);
                await _navigate();
              },
            );
    } else {
      primary = PlannerButton(
        'View Itinerary',
        primary: true,
        icon: Icons.view_timeline_outlined,
        onPressed: _details,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        primary,
        const SizedBox(height: 8),
        PlannerPair(
          trip.canStart
              ? PlannerButton(
                  'Edit Trip',
                  key: const Key('trip_edit'),
                  icon: Icons.edit_outlined,
                  onPressed: _busy ? null : _edit,
                )
              : PlannerButton(
                  'Directions',
                  icon: Icons.directions,
                  onPressed: trip.isFinished ? null : _navigate,
                ),
          PlannerButton(
            'View Details',
            key: const Key('trip_view_details'),
            icon: Icons.visibility_outlined,
            onPressed: _details,
          ),
        ),
      ],
    );
  }
}

/// A saved trip's day-by-day itinerary (screens 08 and 09, read-only).
final class SavedTripItineraryScreen extends StatefulWidget {
  const SavedTripItineraryScreen({
    super.key,
    required this.trip,
    required this.places,
    this.route,
  });

  final TripDetails trip;
  final Map<String, Attraction> places;
  final RouteEstimate? route;

  @override
  State<SavedTripItineraryScreen> createState() =>
      _SavedTripItineraryScreenState();
}

final class _SavedTripItineraryScreenState
    extends State<SavedTripItineraryScreen> {
  int? _day;

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final distance = trip.totalDistanceMeters ?? widget.route?.distanceMeters;
    final driving =
        trip.totalTravelDurationSeconds ?? widget.route?.durationSeconds;
    final visit = trip.days
        .expand((d) => d.stops)
        .fold<int>(0, (n, s) => n + s.visitMinutes);
    final numbers = <String, int>{};
    for (final stop in trip.days.expand((d) => d.stops)) {
      numbers[stop.tripStopId] = numbers.length + 1;
    }

    return PlannerScaffold(
      key: const Key('saved_itinerary'),
      title: 'Trip Itinerary',
      subtitle: trip.title,
      onBack: () => Navigator.of(context).maybePop(),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const AppText('All Days'),
              selected: _day == null,
              selectedColor: PlannerColors.mint,
              side: const BorderSide(color: PlannerColors.edge),
              onSelected: (_) => setState(() => _day = null),
            ),
            for (final day in trip.days)
              ChoiceChip(
                label: Text('Day ${day.dayNumber}'),
                selected: _day == day.dayNumber,
                selectedColor: PlannerColors.mint,
                side: const BorderSide(color: PlannerColors.edge),
                onSelected: (_) => setState(() => _day = day.dayNumber),
              ),
          ],
        ),
        for (final day in trip.days) ...[
          if (_day == null || _day == day.dayNumber) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 12, color: dayColor(day.dayNumber)),
                  const SizedBox(width: 8),
                  Text(
                    'Day ${day.dayNumber} – ${formatDay(day.localDate)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (day.stops.isEmpty)
              const Text(
                'Free day — no places planned.',
                style: TextStyle(color: PlannerColors.muted),
              ),
          ],
          for (final stop in day.stops)
            if (_day == null || _day == day.dayNumber)
              PlannerPlaceRow(
                number: numbers[stop.tripStopId],
                name: stop.attractionName,
                district: trip.districtName,
                subtitle:
                    '${stopTiming(stop.arrival, stop.departure)}\n'
                    '${widget.places[stop.attractionId]?.distanceKm == null ? '' : '${widget.places[stop.attractionId]!.distanceKm!.toStringAsFixed(1)} km • '}'
                    'Visit ${visitLabel(stop.visitMinutes)}',
              ),
        ],
        const SizedBox(height: 10),
        const PlannerHeading('Trip Summary'),
        PlannerSummaryRow(
          icon: Icons.timer_outlined,
          label: 'Duration',
          value: tripLengthLabel(trip.days.length),
        ),
        PlannerSummaryRow(
          icon: Icons.flag_outlined,
          label: 'Start / End',
          value: '${trip.startName} → ${trip.destinationName}',
        ),
        PlannerSummaryRow(
          icon: Icons.place_outlined,
          label: 'Places',
          value: '${trip.totalStops} Places',
        ),
        PlannerSummaryRow(
          icon: Icons.route,
          label: 'Total Distance',
          value: distance == null ? '—' : '~ ${formatDistance(distance)}',
        ),
        PlannerSummaryRow(
          icon: Icons.directions_car_outlined,
          label: 'Driving Time',
          value: driving == null ? '—' : '~ ${formatDuration(driving)}',
        ),
        PlannerSummaryRow(
          icon: Icons.schedule,
          label: 'Time at Places',
          value: visitLabel(visit),
        ),
      ],
    );
  }
}
