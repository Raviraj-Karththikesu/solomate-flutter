import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:flutter/foundation.dart';

import 'in_app_navigation_screen.dart';

import '../../../core/config/maps_config.dart';
import '../domain/trip_models.dart';
import '../domain/trip_progress.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'place_detail_screen.dart';
import 'trip_map.dart';
import 'trip_plan_details_view.dart';
import 'trip_ui.dart';
import '../../../core/theme/solo_colors.dart';

/// Active trip dashboard. The route is a planned road estimate, not live GPS
/// tracking until the traveler opens the embedded Android guidance page.
class TripNavigationView extends StatefulWidget {
  const TripNavigationView({
    super.key,
    required this.trip,
    required this.repository,
    required this.places,
    required this.onEnd,
    required this.onRefresh,
    required this.busy,
  });
  final TripDetails trip;
  final TripPlanningApiRepository repository;
  final Future<Map<String, Attraction>> places;
  final ValueChanged<String> onEnd;
  final VoidCallback onRefresh;
  final bool busy;

  @override
  State<TripNavigationView> createState() => _TripNavigationViewState();
}

class _TripNavigationViewState extends State<TripNavigationView> {
  final _camera = TripMapController();
  late Future<RouteEstimate> _estimate;
  int _selected = 0;
  bool _terrain = true;
  late String _version;
  final Map<String, String> _progress = {};
  bool _saving = false;
  bool _needsReload = false;
  bool get _locked =>
      widget.busy || _saving || _openingNavigation || _needsReload;
  String _statusOf(TripStop s) => _progress[s.tripStopId] ?? s.stopStatus;
  bool _isOpen(TripStop s) => isOpenTripStop(_statusOf(s));
  int get _visited => _stops.where((s) => _statusOf(s) == 'Visited').length;
  int get _skipped => _stops.where((s) => _statusOf(s) == 'Skipped').length;
  int get _nextIndex =>
      nextTripStopIndex([for (final s in _stops) _statusOf(s)]);
  List<TripDay> get _progressDays => [
    for (final d in _trip.days)
      TripDay(
        dayNumber: d.dayNumber,
        localDate: d.localDate,
        stops: [for (final s in d.stops) s.withStatus(_statusOf(s))],
      ),
  ];

  double _zoom = 14;

  TripDetails get _trip => widget.trip;
  List<TripStop> get _stops => [for (final day in _trip.days) ...day.stops];
  TripAnchor get _origin =>
      TripAnchor(_trip.startName, _trip.startLatitude, _trip.startLongitude);
  TripAnchor get _finish => TripAnchor(
    _trip.destinationName,
    _trip.destinationLatitude,
    _trip.destinationLongitude,
  );

  @override
  void initState() {
    super.initState();
    _version = _trip.rowVersion;
    _selected = _nextIndex;
    _estimate = _loadEstimate();
  }

  Future<RouteEstimate> _loadEstimate() => widget.repository.estimate(
    districtId: _trip.districtId,
    start: _origin,
    destination: _finish,
    startDate: _trip.startDate,
    endDate: _trip.endDate,
    stops: [
      for (final stop in _stops)
        DraftStop(_place(stop, const {}), visitMinutes: stop.visitMinutes),
    ],
  );

  Attraction _place(TripStop stop, Map<String, Attraction> places) =>
      places[stop.attractionId] ??
      stop.attraction ??
      Attraction(
        attractionId: stop.attractionId,
        districtId: _trip.districtId,
        name: stop.attractionName,
        defaultVisitMinutes: stop.visitMinutes,
      );

  bool _hasCoordinates(Attraction p) =>
      p.latitude != null &&
      p.longitude != null &&
      p.latitude!.isFinite &&
      p.longitude!.isFinite &&
      p.latitude!.abs() <= 90 &&
      p.longitude!.abs() <= 180;

  RouteLeg? _leg(RouteEstimate? route, TripStop stop) {
    if (route == null || !route.isAvailable) return null;
    final index = _stops.indexWhere((s) => s.tripStopId == stop.tripStopId);
    if (index < 0) return null;
    final previousId = index == 0 ? null : _stops[index - 1].attractionId;
    final matches = route.legs
        .where(
          (leg) =>
              leg.toAttractionId == stop.attractionId &&
              leg.fromAttractionId == previousId &&
              leg.status.toLowerCase() == 'available',
        )
        .toList();
    // Never display another occurrence's estimate when the leg is ambiguous.
    return matches.length == 1 ? matches.single : null;
  }

  int _dayFor(TripStop stop) {
    for (final day in _trip.days) {
      if (day.stops.any((s) => s.tripStopId == stop.tripStopId))
        return day.dayNumber;
    }
    return 1;
  }

  List<MapStop> _pins(Map<String, Attraction> places) => [
    MapStop(
      label: _origin.name,
      latitude: _origin.latitude,
      longitude: _origin.longitude,
      markerText: 'S',
    ),
    for (final (index, stop) in _stops.indexed)
      if (_hasCoordinates(_place(stop, places)))
        MapStop(
          label: stop.attractionName,
          latitude: _place(stop, places).latitude!,
          longitude: _place(stop, places).longitude!,
          markerText: '${index + 1}',
          day: _dayFor(stop),
        ),
    if (_origin.latitude != _finish.latitude ||
        _origin.longitude != _finish.longitude)
      MapStop(
        label: _finish.name,
        latitude: _finish.latitude,
        longitude: _finish.longitude,
        markerText: 'F',
      ),
  ];

  void _focus(Attraction place, [double? zoom]) {
    if (!_hasCoordinates(place)) return;
    if (zoom != null) _zoom = zoom.clamp(3.0, 20.0).toDouble();
    _camera.move(place.latitude!, place.longitude!, _zoom);
  }

  void _select(int index, Map<String, Attraction> places) {
    if (_locked || index < 0 || index >= _stops.length) return;
    setState(() => _selected = index);
    _focus(_place(_stops[index], places));
  }

  bool _canNavigate(Attraction place) =>
      _hasCoordinates(place) || (place.googlePlaceId?.isNotEmpty ?? false);

  bool _openingNavigation = false;

  Future<bool> _saveProgress(TripStop stop, String status) async {
    if (_saving || _needsReload || widget.busy || !_isOpen(stop)) return false;
    setState(() => _saving = true);
    try {
      final version = await widget.repository.saveStopProgress(
        _trip.tripId,
        stop.tripStopId,
        status,
        _version,
      );
      if (!mounted) return false;
      setState(() {
        _version = version;
        if (status == 'Current') {
          for (final other in _stops) {
            if (_statusOf(other) == 'Current')
              _progress[other.tripStopId] = 'Pending';
          }
        }
        _progress[stop.tripStopId] = status;
        if (status != 'Current') _selected = _nextIndex;
      });
      return true;
    } catch (_) {
      if (mounted) {
        setState(() => _needsReload = true);
        SoloNotice.of(context).show(
          const NoticeMessage(
            kind: NoticeKind.error,
            content: Text(
              'Progress could not be confirmed. Reload the trip before trying again.',
            ),
          ),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmProgress(
    TripStop stop,
    String status, {
    bool arrived = false,
  }) async {
    if (_locked || !_isOpen(stop)) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          status == 'Visited' ? 'Mark attraction visited?' : 'Skip attraction?',
        ),
        content: Text(
          status == 'Visited'
              ? '${arrived ? 'Arrival detected. ' : ''}Confirm only after visiting ${stop.attractionName}.'
              : 'Skip ${stop.attractionName}? It will remain in your itinerary as skipped.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const AppText('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const AppText('Confirm'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return;
    if (await _saveProgress(stop, status) && mounted) {
      SoloNotice.of(context).show(
        NoticeMessage(
          kind: NoticeKind.success,
          content: Text(
            _nextIndex < 0
                ? 'All stops resolved. End Trip when ready.'
                : 'Progress saved. Next stop selected.',
          ),
        ),
      );
    }
  }

  Future<void> _externalDirections(Attraction place) async {
    await openTripLink(
      context,
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'travelmode': 'driving',
        'dir_action': 'navigate',
        'destination': _hasCoordinates(place)
            ? '${place.latitude},${place.longitude}'
            : '${place.name}, Sri Lanka',
        if (place.googlePlaceId?.isNotEmpty ?? false)
          'destination_place_id': place.googlePlaceId!,
      }),
    );
  }

  Future<void> _navigate(Attraction place, {bool external = false}) async {
    if (!_canNavigate(place) ||
        _locked ||
        _selected < 0 ||
        _selected >= _stops.length)
      return;
    final stop = _stops[_selected];
    if (!_isOpen(stop)) return;
    setState(() => _openingNavigation = true);
    bool? arrived;
    try {
      // Browser popup must be initiated by the user's tap, before a network await.
      if (kIsWeb) {
        await _externalDirections(place);
        if (mounted && _statusOf(stop) != 'Current')
          await _saveProgress(stop, 'Current');
        return;
      }
      if (_statusOf(stop) != 'Current' && !await _saveProgress(stop, 'Current'))
        return;
      if (!mounted) return;
      if (external || defaultTargetPlatform != TargetPlatform.android) {
        await _externalDirections(place);
      } else {
        arrived = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => InAppNavigationScreen(place: place),
          ),
        );
      }
    } catch (_) {
      if (mounted)
        SoloNotice.of(context).show(
          const NoticeMessage(
            kind: NoticeKind.error,
            content: Text(
              'Unable to open navigation. Try again or use Google Maps.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _openingNavigation = false);
    }
    if (mounted && arrived == true)
      await _confirmProgress(stop, 'Visited', arrived: true);
  }

  Widget _progressCard(TripStop? stop, Attraction? place) {
    final total = _stops.length;
    final resolved = _visited + _skipped;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Trip progress · $resolved/$total resolved',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: total == 0 ? 0 : resolved / total),
            const SizedBox(height: 6),
            Text(
              '$_visited visited · $_skipped skipped · ${total - resolved} remaining',
            ),
            if (_saving) const Text('Saving progress…'),
            if (_needsReload)
              _notice(
                'Progress needs to be reloaded.',
                action: widget.onRefresh,
                actionLabel: 'Reload',
              ),
            if (stop != null && _isOpen(stop)) ...[
              Text('Selected: ${stop.attractionName}'),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: _locked
                        ? null
                        : () => _confirmProgress(stop, 'Visited'),
                    child: const AppText('Mark visited'),
                  ),
                  OutlinedButton(
                    onPressed: _locked
                        ? null
                        : () => _confirmProgress(stop, 'Skipped'),
                    child: const AppText('Skip stop'),
                  ),
                  if (place != null && _canNavigate(place))
                    TextButton(
                      onPressed: _locked
                          ? null
                          : () => _navigate(place, external: true),
                      child: const AppText('Open Google Maps'),
                    ),
                ],
              ),
            ] else if (resolved == total && total > 0)
              const Text('All stops resolved. End Trip when ready.'),
          ],
        ),
      ),
    );
  }

  void _viewItinerary(Map<String, Attraction> places, RouteEstimate? route) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Theme(
          data: tripPlanningTheme(context),
          child: Scaffold(
            appBar: AppBar(
              title: const AppText(
                'SoloMate | Trip Planner',
                style: TextStyle(fontSize: 18),
              ),
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: TripPlanDetailsView(
                    repository: widget.repository,
                    title: _trip.title,
                    district: _trip.districtName,
                    startDate: _trip.startDate,
                    endDate: _trip.endDate,
                    days: _progressDays,
                    places: places,
                    route: route,
                    status: _trip.status,
                    distanceMeters: _trip.totalDistanceMeters,
                    travelSeconds: _trip.totalTravelDurationSeconds,
                    onView: (place) => _viewPlace(place),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _viewPlace(Attraction place) => Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) => PlaceDetailScreen(
        repository: widget.repository,
        place: place,
        district: _trip.districtName,
        origin: _origin,
        selected: true,
        canSelect: false,
        asset: tripDetailPhotoAsset(place),
      ),
    ),
  );

  Future<void> _chooseStop(
    Map<String, Attraction> places,
    RouteEstimate? route,
  ) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: AppText(
                'Trip Stops',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (i, stop) in _stops.indexed)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: i == _selected ? tripGreen : tripMint,
                        foregroundColor: i == _selected
                            ? Colors.white
                            : tripGreen,
                        child: Text('${i + 1}'),
                      ),
                      title: Text(stop.attractionName),
                      subtitle: Text(
                        '${_statusOf(stop)} · Day ${_dayFor(stop)} · ${tripArrivalLabel(stop.arrival)} · ${_plannedDuration(_leg(route, stop))} planned drive',
                      ),
                      trailing: i == _selected
                          ? Icon(Icons.check_circle, color: tripGreen)
                          : const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pop(sheet, i),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && picked != null) _select(picked, places);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: FutureBuilder<Map<String, Attraction>>(
        future: widget.places,
        builder: (context, placesSnapshot) {
          final places =
              placesSnapshot.data ??
              <String, Attraction>{
                for (final s in _stops)
                  if (s.attraction != null) s.attractionId: s.attraction!,
              };
          return FutureBuilder<RouteEstimate>(
            future: _estimate,
            builder: (context, routeSnapshot) {
              final loading =
                  routeSnapshot.connectionState == ConnectionState.waiting;
              final route = loading ? null : routeSnapshot.data;
              final stop = _selected < 0 || _selected >= _stops.length
                  ? null
                  : _stops[_selected];
              final place = stop == null ? null : _place(stop, places);
              final leg = stop == null ? null : _leg(route, stop);
              final pins = _pins(places);
              final line = route?.isAvailable == true
                  ? route?.encodedPolyline
                  : null;
              final hasLine = TripMap.routeOf(line) != null;
              final mapAllowed =
                  MapsConfig.hasGoogleKey ||
                  !_stops.any((s) => _place(s, places).googlePlaceId != null);
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 8),
                      children: [
                        TripHero(
                          title: 'Start Trip',
                          subtitle: 'Follow your planned route and explore with ease.',
                          district: _trip.districtName,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                          child: _titleCard(),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _progressCard(stop, place),
                              if (placesSnapshot.hasError)
                                _notice(
                                  'Some attraction details could not be refreshed.',
                                  action: widget.onRefresh,
                                  actionLabel: 'Reload',
                                ),
                              if (!mapAllowed)
                                _notice(
                                  'Google Maps is required for Google-discovered stops.',
                                )
                              else ...[
                                // Controls outside the platform map surface also work on web.
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: tripGreen,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.navigation_outlined,
                                        size: 30,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              place == null
                                                  ? 'Trip route'
                                                  : 'Navigate to ${place.name}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15,
                                              ),
                                            ),
                                            Text(
                                              kIsWeb ||
                                                      defaultTargetPlatform !=
                                                          TargetPlatform.android
                                                  ? 'Planned route • Open Google Maps for guidance'
                                                  : 'Planned route • Start Navigation for live Android guidance',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TripMap(
                                  stops: pins,
                                  encodedPolyline: line,
                                  height: 240,
                                  terrain: _terrain,
                                  controller: _camera,
                                  onStopTap: (pin) {
                                    final n = int.tryParse(
                                      pin.markerText ?? '',
                                    );
                                    if (n != null) _select(n - 1, places);
                                  },
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    IconButton(
                                      tooltip: 'Switch map type',
                                      onPressed: () =>
                                          setState(() => _terrain = !_terrain),
                                      icon: Icon(
                                        Icons.layers_outlined,
                                        color: tripGreen,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Centre selected stop',
                                      onPressed:
                                          place != null &&
                                              _hasCoordinates(place)
                                          ? () => _focus(place)
                                          : null,
                                      icon: const Icon(Icons.my_location),
                                    ),
                                    IconButton(
                                      tooltip: 'Zoom in',
                                      onPressed:
                                          place != null &&
                                              _hasCoordinates(place)
                                          ? () => _focus(place, _zoom + 1)
                                          : null,
                                      icon: const Icon(Icons.add),
                                    ),
                                    IconButton(
                                      tooltip: 'Zoom out',
                                      onPressed:
                                          place != null &&
                                              _hasCoordinates(place)
                                          ? () => _focus(place, _zoom - 1)
                                          : null,
                                      icon: const Icon(Icons.remove),
                                    ),
                                    IconButton(
                                      tooltip: 'Full-screen route',
                                      onPressed: () =>
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => TripMapScreen(
                                                title: _trip.title,
                                                stops: pins,
                                                encodedPolyline: line,
                                                summary: hasLine
                                                    ? 'Planned road route'
                                                    : 'Trip locations',
                                              ),
                                            ),
                                          ),
                                      icon: const Icon(Icons.fullscreen),
                                    ),
                                  ],
                                ),
                                if (loading) const LinearProgressIndicator(),
                                if (!loading && !hasLine)
                                  _notice(
                                    'Road estimate is unavailable. You can still request directions for a stop.',
                                    action: () => setState(
                                      () => _estimate = _loadEstimate(),
                                    ),
                                    actionLabel: 'Retry route',
                                  ),
                                if (hasLine)
                                  Text(
                                    kIsWeb ||
                                            defaultTargetPlatform !=
                                                TargetPlatform.android
                                        ? 'Whole planned road route. Confirm visits manually after using external directions.'
                                        : 'Whole planned road route. Live GPS and arrival detection run on the Android guidance screen.',
                                    style: TextStyle(fontSize: 11),
                                  ),
                              ],
                              const SizedBox(height: 6),
                              _stats(place, leg),
                              const Padding(
                                padding: EdgeInsets.fromLTRB(2, 7, 2, 4),
                                child: Text(
                                  'Estimates are from the previous planned stop (or trip start), not your current GPS location. Start Navigation for live distance and driving time.',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                              Row(
                                children: [
                                  Icon(
                                    Icons.place_outlined,
                                    color: tripGreen,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      'Trip Itinerary${stop == null ? '' : ' – Day ${_dayFor(stop)}'}',
                                      style: const TextStyle(
                                        color: tripInk,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _viewItinerary(places, route),
                                    child: const AppText(
                                      'View Itinerary ›',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              if (_stops.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text(
                                    'No scheduled stops are available.',
                                  ),
                                )
                              else
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final (i, item) in _stops.indexed)
                                        _stopCard(
                                          i,
                                          item,
                                          _place(item, places),
                                          _leg(route, item),
                                          places,
                                        ),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 12),
                              const SizedBox(
                                height: 70,
                                width: double.infinity,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    CustomPaint(painter: _NavigationHills()),
                                    Positioned(
                                      right: 48,
                                      bottom: 12,
                                      child: Icon(
                                        Icons.hiking,
                                        size: 43,
                                        color: Color(0xFF297D60),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final stopsButton = OutlinedButton(
                          onPressed: _locked || _stops.isEmpty
                              ? null
                              : () => _chooseStop(places, route),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tripGreen,
                            side: BorderSide(color: tripGreen),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 11,
                            ),
                            minimumSize: const Size(0, 48),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const AppText(
                            'Trip Stops',
                            textAlign: TextAlign.center,
                          ),
                        );
                        final navigateButton = TripActionButton(
                          label:
                              kIsWeb ||
                                  defaultTargetPlatform !=
                                      TargetPlatform.android
                              ? 'Open Google Maps'
                              : 'Start Navigation',
                          onPressed:
                              _locked ||
                                  stop == null ||
                                  !_isOpen(stop) ||
                                  place == null ||
                                  !_canNavigate(place)
                              ? null
                              : () => _navigate(place),
                        );
                        final endButton = OutlinedButton(
                          onPressed: _locked
                              ? null
                              : () => widget.onEnd(_version),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB42318),
                            side: const BorderSide(color: Color(0xFFB42318)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 11,
                            ),
                            minimumSize: const Size(0, 48),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: Text(
                            widget.busy ? 'Updating…' : '■ End Trip',
                            textAlign: TextAlign.center,
                          ),
                        );
                        if (constraints.maxWidth >= 360)
                          return Row(
                            children: [
                              Expanded(flex: 2, child: stopsButton),
                              const SizedBox(width: 5),
                              Expanded(flex: 3, child: navigateButton),
                              const SizedBox(width: 5),
                              Expanded(flex: 2, child: endButton),
                            ],
                          );
                        return Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: stopsButton),
                                const SizedBox(width: 6),
                                Expanded(flex: 2, child: navigateButton),
                              ],
                            ),
                            const SizedBox(height: 5),
                            SizedBox(width: double.infinity, child: endButton),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    ),
  );

  Widget _notice(
    String message, {
    VoidCallback? action,
    String actionLabel = 'Retry',
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: Color(0xFF805200), fontSize: 12),
          ),
        ),
        if (action != null)
          TextButton(onPressed: action, child: Text(actionLabel)),
      ],
    ),
  );

  Widget _titleCard() => Card(
    margin: const EdgeInsets.only(bottom: 7),
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            height: 85,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                TripHero.imageFor(_trip.districtName),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => ColoredBox(
                  color: tripMint,
                  child: Icon(Icons.landscape_outlined, color: tripGreen),
                ),
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _trip.title,
                  style: const TextStyle(
                    color: tripInk,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
                Text(
                  '${formatDay(_trip.startDate)} – ${formatDay(_trip.endDate)} (${tripCalendarDays(_trip.startDate, _trip.endDate)} days)',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  '${_trip.districtName}, Sri Lanka',
                  style: const TextStyle(fontSize: 12),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tripMint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '▶ In Progress',
                    style: TextStyle(
                      color: tripGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  String _plannedDistance(RouteLeg? leg) {
    final meters = leg?.distanceMeters;
    return meters == null || meters < 0 ? '—' : formatDistance(meters);
  }

  String _plannedDuration(RouteLeg? leg) {
    final seconds = leg?.durationSeconds;
    if (seconds == null || seconds < 0) return '—';
    if (seconds > 0 && seconds < 60) return '<1 min';
    return formatDuration(seconds);
  }

  Widget _stats(Attraction? place, RouteLeg? leg) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metric(
            Icons.directions_car_outlined,
            'Planned distance',
            _plannedDistance(leg),
          ),
          _metric(Icons.schedule, 'Planned drive', _plannedDuration(leg)),
          _metric(Icons.alt_route, 'Selected stop', place?.name ?? 'None'),
        ],
      ),
    ),
  );

  Widget _metric(IconData icon, String title, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          Icon(icon, color: tripGreen, size: 24),
          AppText(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11),
          ),
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );

  Widget _stopCard(
    int index,
    TripStop stop,
    Attraction place,
    RouteLeg? leg,
    Map<String, Attraction> places,
  ) => SizedBox(
    width: 150,
    child: Card(
      margin: const EdgeInsets.only(right: 7, bottom: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: index == _selected ? tripGreen : SoloColors.border,
          width: index == _selected ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => _select(index, places),
              child: Stack(
                children: [
                  TripPlacePhoto(
                    repository: widget.repository,
                    place: place,
                    asset: tripDetailPhotoAsset(place),
                    height: 90,
                  ),
                  Positioned(
                    top: 5,
                    left: 5,
                    child: CircleAvatar(
                      radius: 13,
                      backgroundColor: tripGreen,
                      foregroundColor: Colors.white,
                      child: Text('${index + 1}'),
                    ),
                  ),
                ],
              ),
            ),
            TripPlaceCredits(place: place),
            InkWell(
              onTap: () => _viewPlace(place),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  stop.attractionName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: tripInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            Text(
              '${_statusOf(stop)} · Day ${_dayFor(stop)} · ${tripArrivalLabel(stop.arrival)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
            FilledButton.tonal(
              onPressed: !_canNavigate(place) || _locked || !_isOpen(stop)
                  ? null
                  : () {
                      _select(index, places);
                      _navigate(place);
                    },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                (leg?.durationSeconds == null || leg!.durationSeconds! < 0)
                    ? 'Navigate'
                    : 'Navigate (${_plannedDuration(leg)} planned)',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NavigationHills extends CustomPainter {
  const _NavigationHills();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void hill(Color c, List<(double, double)> points) {
      final p = Path()..moveTo(0, h);
      for (final point in points) {
        p.lineTo(w * point.$1, h * point.$2);
      }
      p.lineTo(w, h);
      p.close();
      canvas.drawPath(p, Paint()..color = c);
    }

    hill(const Color(0xFFDCEEDD), [
      (0, .6),
      (.15, .3),
      (.36, .61),
      (.55, .22),
      (.73, .6),
      (1, .36),
    ]);
    hill(const Color(0xFFAFD8C0), [
      (0, .8),
      (.22, .5),
      (.40, .78),
      (.64, .46),
      (.82, .68),
      (1, .5),
    ]);
    hill(const Color(0xFF72B49B), [
      (0, .95),
      (.35, .78),
      (.57, .88),
      (.76, .6),
      (1, .78),
    ]);
  }

  @override
  bool shouldRepaint(covariant _NavigationHills oldDelegate) => false;
}
