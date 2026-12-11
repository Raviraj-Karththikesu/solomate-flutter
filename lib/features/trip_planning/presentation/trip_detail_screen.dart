import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/config/maps_config.dart';
import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import '../../../app/solo_services_scope.dart';
import '../../local_lens/domain/local_lens_models.dart';
import '../../local_lens/infrastructure/local_lens_api_repository.dart';
import 'trip_local_lens.dart';
import 'trip_map.dart';
import 'trip_wizard_screen.dart';
import 'trip_ui.dart';
import 'place_detail_screen.dart';
import 'trip_plan_details_view.dart';
import 'trip_navigation_view.dart';
import '../../../core/theme/solo_colors.dart';

/// Colours for a trip status chip.
(Color, Color) tripStatusColors(String status) => switch (status) {
  'InProgress' => (SoloPalette.informationSurface, SoloPalette.information),
  'Completed' => (SoloPalette.successSurface, SoloPalette.success),
  'Cancelled' => (SoloPalette.dangerSurface, SoloPalette.danger),
  _ => (SoloColors.surfaceMuted, SoloColors.brand),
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
  Future<Map<String, Attraction>>? _places;
  String? _placesKey;
  Future<RouteEstimate>? _roadRoute;
  String? _roadKey;
  Future<List<LocalLensListing>>? _services;
  String? _servicesKey;

  /// Local Lens services within 3 km of the trip's places, nearest first. A
  /// failure only hides the section; the trip itself is unaffected.
  Future<List<LocalLensListing>> _servicesNear(List<MapStop> stops) {
    final key = stops.map((s) => '${s.latitude},${s.longitude}').join('|');
    if (_servicesKey == key && _services != null) return _services!;
    final api = context
        .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
        ?.services
        .protectedApi;
    _servicesKey = key;
    return _services = api == null
        ? Future.value(const [])
        : nearbyServices(LocalLensApiRepository(api), stops);
  }

  String _tripKey(TripDetails trip) => '${trip.tripId}:${trip.rowVersion}';

  TripAnchor _origin(TripDetails trip) =>
      TripAnchor(trip.startName, trip.startLatitude, trip.startLongitude);
  TripAnchor _destination(TripDetails trip) => TripAnchor(
    trip.destinationName,
    trip.destinationLatitude,
    trip.destinationLongitude,
  );

  void _loadRoad(TripDetails trip) {
    setState(() {
      _roadKey = _tripKey(trip);
      _roadRoute = widget.repository.estimate(
        districtId: trip.districtId,
        start: _origin(trip),
        destination: _destination(trip),
        startDate: trip.startDate,
        endDate: trip.endDate,
        stops: [
          for (final day in trip.days)
            for (final stop in day.stops)
              DraftStop(
                stop.attraction ?? Attraction(
                  attractionId: stop.attractionId,
                  districtId: trip.districtId,
                  name: stop.attractionName,
                ),
                visitMinutes: stop.visitMinutes,
              ),
        ],
      );
    });
  }

  Future<void> _openDirections(MapStop stop) async {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${stop.latitude},${stop.longitude}',
      'travelmode': 'driving',
      'dir_action': 'navigate',
    });
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      /* show a clear failure below */
    }
    if (!mounted) return;
    SoloNotice.of(context).show(
      const NoticeMessage(kind: NoticeKind.error, content: Text('Could not open Google Maps.')),
    );
  }

  Future<Map<String, Attraction>> _placesFor(TripDetails trip) {
    final key = _tripKey(trip);
    if (_placesKey == key && _places != null) return _places!;
    _placesKey = key;
    return _places = () async {
      final result = <String, Attraction>{
        for (final day in trip.days) for (final stop in day.stops)
          if (stop.attraction != null) stop.attractionId: stop.attraction!,
      };
      if (trip.days.any((day) => day.stops.any((stop) => stop.attraction == null))) {
        try {
          final places = await widget.repository.searchAttractions(districtId: trip.districtId, origin: _origin(trip), radiusKm: 500);
          for (final place in places) { result.putIfAbsent(place.attractionId, () => place); }
        } on Object { if (result.isEmpty) rethrow; }
      }
      return result;
    }();
  }

  /// Stop coordinates come from the attraction catalogue (saved stops carry none).
  Future<List<MapStop>> _stopsFor(TripDetails trip) {
    final key = '${trip.tripId}:${trip.rowVersion}';
    if (_mapKey == key && _mapStops != null) return _mapStops!;
    _mapKey = key;

    return _mapStops = () async {
      final byId = await _placesFor(trip);
      final sameAnchor =
          trip.startLatitude == trip.destinationLatitude &&
          trip.startLongitude == trip.destinationLongitude;
      final stops = <MapStop>[
        MapStop(
          label: sameAnchor
              ? 'Start / finish: ${trip.startName}'
              : 'Start: ${trip.startName}',
          latitude: trip.startLatitude,
          longitude: trip.startLongitude,
          markerText: sameAnchor ? 'S/F' : 'S',
        ),
      ];
      var number = 0;

      for (final day in trip.days) {
        for (final stop in day.stops) {
          number++;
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
                markerText: '$number',
              ),
            );
          }
        }
      }

      if (!sameAnchor) {
        stops.add(
          MapStop(
            label: 'Finish: ${trip.destinationName}',
            latitude: trip.destinationLatitude,
            longitude: trip.destinationLongitude,
            markerText: 'F',
          ),
        );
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
            child: const AppText('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    String? message;
    var kind = NoticeKind.success;

    try {
      await action();
      message = success;
    } on Object catch (error) {
      message = _explain(failureOf(error));
      kind = NoticeKind.error;
      leaveAfter = false;
    }

    if (!mounted) return;

    if (message != null) {
      SoloNotice.of(context)
        ..hide()
        ..show(NoticeMessage(kind: kind, content: AppText(message)));
    }

    if (leaveAfter) {
      setState(() => _busy = false);
      Navigator.of(context).pop();
    } else {
      try { await _trip.load(); }
      finally { if (mounted) setState(() => _busy = false); }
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
    return Theme(
      data: tripPlanningTheme(context),
      child: Scaffold(
        appBar: AppBar(title: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.terrain), SizedBox(width: 6), Flexible(child: AppText('SoloMate | Trip Planner', style: TextStyle(fontSize: 18), overflow: TextOverflow.ellipsis))])),
        body: SafeArea(
          child: LoadableView<TripDetails>(
            source: _trip,
            loadingMessage: 'Loading trip...',
            builder: (context, trip) => trip.status == 'InProgress'
                ? TripNavigationView(
                    key: ValueKey('active:${_tripKey(trip)}'),
                    trip: trip, repository: widget.repository,
                    places: _placesFor(trip), busy: _busy,
                    onRefresh: () { setState(() { _places = null; _placesKey = null; }); _trip.load(); },
                    onEnd: (version) => _run('End this trip?',
                      'This marks your trip completed even if some stops are still pending. Your saved itinerary and visit statuses will remain in My Trips.',
                      () => widget.repository.complete(trip.tripId, version),
                      success: 'Trip completed.'),
                  ) : _body(context, trip),
          ),
        ),
      ),
    );
  }

  Future<void> _edit(TripDetails trip, {int initialStep = 0}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TripWizardScreen(repository: widget.repository, editing: trip, initialStep: initialStep)));
    if (mounted) await _trip.load();
  }

  Widget _body(BuildContext context, TripDetails trip) => Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: Column(children: [
    Expanded(child: FutureBuilder<Map<String, Attraction>>(
      key: ValueKey(_tripKey(trip)), future: _placesFor(trip), builder: (context, places) => FutureBuilder<RouteEstimate>(
        key: ValueKey(_tripKey(trip)), future: _roadKey == _tripKey(trip) ? _roadRoute : null,
        builder: (context, road) => TripPlanDetailsView(
          key: ValueKey(_tripKey(trip)), repository: widget.repository, title: trip.title, district: trip.districtName,
          startDate: trip.startDate, endDate: trip.endDate, days: trip.days, places: places.data ?? const {},
          route: road.connectionState == ConnectionState.done ? road.data : null,
          distanceMeters: trip.totalDistanceMeters, travelSeconds: trip.totalTravelDurationSeconds,
          status: trip.status,
          onEdit: !_busy && trip.canStart ? () => _edit(trip) : null,
          onView: (place) => Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => PlaceDetailScreen(repository: widget.repository, place: place, district: trip.districtName, origin: _origin(trip), selected: true, canSelect: false, asset: tripDetailPhotoAsset(place)))),
          warning: places.hasError ? 'Attraction details could not be refreshed. Saved itinerary is still available.' : null,
          extraSummary: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${trip.startName} → ${trip.destinationName}'),
            _mapCard(context, trip),
            for (final warning in trip.warnings) Padding(padding: const EdgeInsets.all(5), child: Text(warning, style: const TextStyle(fontSize: 12))),
          ]),
        ),
      ),
    )),
    _actions(context, trip),
  ])));

  Widget _mapCard(BuildContext context, TripDetails trip) {
    if (!MapsConfig.hasGoogleKey && trip.days.any((day) => day.stops.any((stop) => stop.attraction?.googlePlaceId != null))) {
      return const Text('Google Maps is required to display this saved route.');
    }
    return FutureBuilder<List<MapStop>>(
      future: _stopsFor(trip),
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return const Text('Map locations could not be loaded.');
        final stops = snapshot.data;
        if (stops == null) return const LinearProgressIndicator();
        if (stops.isEmpty) return const Text('No map locations are available.');
        return FutureBuilder<RouteEstimate>(
          key: ValueKey(_tripKey(trip)),
          future: _roadKey == _tripKey(trip) ? _roadRoute : null,
          builder: (context, routeSnapshot) {
            final loading =
                routeSnapshot.connectionState == ConnectionState.waiting;
            final result = loading ? null : routeSnapshot.data;
            final line = result?.isAvailable == true
                ? result?.encodedPolyline
                : null;
            final valid = TripMap.routeOf(line) != null;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      valid ? 'Road route (fresh estimate)' : 'Trip locations',
                      style: TextStyle(
                        color: tripGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<List<LocalLensListing>>(
                      future: _servicesNear(stops),
                      builder: (context, servicesSnapshot) {
                        final services =
                            servicesSnapshot.data ?? const <LocalLensListing>[];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TripMap(
                              stops: stops,
                              encodedPolyline: line,
                              height: 200,
                              interactive: false,
                              services: [
                                for (final s in services)
                                  MapServicePin(
                                    id: s.id,
                                    label: s.title,
                                    latitude: s.latitude!,
                                    longitude: s.longitude!,
                                  ),
                              ],
                            ),
                            if (services.isNotEmpty)
                              ServicesAlongTrip(services: services),
                          ],
                        );
                      },
                    ),
                    if (!valid)
                      const Text(
                        'No road route loaded yet.',
                        style: TextStyle(fontSize: 12),
                      ),
                    if (routeSnapshot.hasError ||
                        (!loading && result != null && !valid))
                      const Text(
                        'Road route could not be refreshed. You can still view the saved itinerary.',
                      ),
                    if (loading) const LinearProgressIndicator(),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: loading ? null : () => _loadRoad(trip),
                          child: Text(
                            valid ? 'Refresh road route' : 'Load road route',
                          ),
                        ),
                        OutlinedButton(
                          key: const Key('trip_open_map'),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => TripMapScreen(
                                title: trip.title,
                                stops: stops,
                                encodedPolyline: line,
                                summary: valid
                                    ? '${formatDistance(result?.distanceMeters)} - ${formatDuration(result?.durationSeconds)}'
                                    : 'Selected locations',
                              ),
                            ),
                          ),
                          child: const AppText('Map view'),
                        ),
                      ],
                    ),
                    if (trip.canComplete) ...[
                      const Text(
                        'Open directions to a selected stop in Google Maps. Live navigation is handled outside SoloMate.',
                      ),
                      for (final stop in stops.where(
                        (s) => int.tryParse(s.markerText ?? '') != null,
                      ))
                        TextButton.icon(
                          onPressed: () => _openDirections(stop),
                          icon: const Icon(Icons.navigation_outlined),
                          label: Text('Directions: ${stop.label}'),
                        ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _actions(BuildContext context, TripDetails trip) {
    final repository = widget.repository;
    return Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 10), child: Row(children: [
      Expanded(child: TripActionButton(label: trip.status == 'Draft' ? 'Draft' : '✓ Saved', secondary: true)),
      const SizedBox(width: 5),
      Expanded(child: TripActionButton(label: 'Share', secondary: true, onPressed: _busy ? null : () => copyTripPlan(context, trip.title, trip.districtName, trip.startDate, trip.endDate, trip.days))),
      if (!trip.isFinished) ...[
        const SizedBox(width: 5),
        Expanded(child: TripActionButton(label: trip.canComplete ? 'Finish Trip' : 'Start Trip', isLoading: _busy,
          onPressed: _busy ? null : trip.status == 'Saved' ? () => _run('Start this trip?', 'It will be marked in progress.', () => repository.start(trip.tripId, trip.rowVersion), success: 'Trip started.') : null)),
      ],
    ]));
  }
}
