import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'in_app_navigation_screen.dart';

import '../../../core/config/maps_config.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'place_detail_screen.dart';
import 'trip_map.dart';
import 'trip_plan_details_view.dart';
import 'trip_ui.dart';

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
  final VoidCallback onEnd, onRefresh;
  final bool busy;

  @override
  State<TripNavigationView> createState() => _TripNavigationViewState();
}

class _TripNavigationViewState extends State<TripNavigationView> {
  final _camera = TripMapController();
  late Future<RouteEstimate> _estimate;
  int _selected = 0;
  bool _terrain = true;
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
    for (final leg in route.legs) {
      if (leg.toAttractionId == stop.attractionId &&
          leg.status.toLowerCase() == 'available')
        return leg;
    }
    return null;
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
    if (index < 0 || index >= _stops.length) return;
    setState(() => _selected = index);
    _focus(_place(_stops[index], places));
  }

  bool _canNavigate(Attraction place) =>
      _hasCoordinates(place) || (place.googlePlaceId?.isNotEmpty ?? false);

  bool _openingNavigation = false;

  Future<void> _navigate(Attraction place) async {
    if (!_canNavigate(place) || _openingNavigation) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Live navigation is available on Android. This platform supports the planned route preview.',
          ),
        ),
      );
      return;
    }
    final selectedIndex = _selected;
    _openingNavigation = true;
    try {
      final arrived = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => InAppNavigationScreen(place: place),
        ),
      );
      if (mounted && arrived == true) {
        if (selectedIndex + 1 < _stops.length) {
          setState(() => _selected = selectedIndex + 1);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Arrival detected. Next stop selected. Start when ready.',
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Final stop reached. End Trip when your visit is complete.',
              ),
            ),
          );
        }
      }
    } finally {
      _openingNavigation = false;
    }
  }

  void _viewItinerary(Map<String, Attraction> places, RouteEstimate? route) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Theme(
          data: tripPlanningTheme(),
          child: Scaffold(
            appBar: AppBar(
              title: const Text(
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
                    days: _trip.days,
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
              child: Text(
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
                        'Day ${_dayFor(stop)} · ${tripArrivalLabel(stop.arrival)} · ${formatDuration(_leg(route, stop)?.durationSeconds)} planned drive',
                      ),
                      trailing: i == _selected
                          ? const Icon(Icons.check_circle, color: tripGreen)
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
              final stop = _stops.isEmpty
                  ? null
                  : _stops[_selected.clamp(0, _stops.length - 1).toInt()];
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
                                            const Text(
                                              'Planned route • Start Navigation for live Android guidance',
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
                                      icon: const Icon(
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
                                    'Road estimate is unavailable. You can still start Android navigation for a stop.',
                                    action: () => setState(
                                      () => _estimate = _loadEstimate(),
                                    ),
                                    actionLabel: 'Retry route',
                                  ),
                                if (hasLine)
                                  const Text(
                                    'Whole planned road route. Live GPS and arrival detection run on the Android guidance screen.',
                                    style: TextStyle(fontSize: 11),
                                  ),
                              ],
                              const SizedBox(height: 6),
                              _stats(place, leg),
                              const Padding(
                                padding: EdgeInsets.fromLTRB(2, 7, 2, 4),
                                child: Text(
                                  'Distance and time are planned incoming road-leg estimates, not remaining distance or live ETA.',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(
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
                                    child: const Text(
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
                          onPressed: widget.busy || _stops.isEmpty
                              ? null
                              : () => _chooseStop(places, route),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tripGreen,
                            side: const BorderSide(color: tripGreen),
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
                          child: const Text(
                            'Trip Stops',
                            textAlign: TextAlign.center,
                          ),
                        );
                        final navigateButton = TripActionButton(
                          label: 'Start Navigation',
                          onPressed:
                              widget.busy ||
                                  place == null ||
                                  !_canNavigate(place)
                              ? null
                              : () => _navigate(place),
                        );
                        final endButton = OutlinedButton(
                          onPressed: widget.busy ? null : widget.onEnd,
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
                errorBuilder: (_, _, _) => const ColoredBox(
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
                  child: const Text(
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

  Widget _stats(Attraction? place, RouteLeg? leg) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metric(
            Icons.directions_car_outlined,
            'Distance',
            formatDistance(leg?.distanceMeters),
          ),
          _metric(
            Icons.schedule,
            'Est. drive',
            formatDuration(leg?.durationSeconds),
          ),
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
          Text(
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
          color: index == _selected ? tripGreen : const Color(0xFFE2E8DF),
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
              'Day ${_dayFor(stop)} · ${tripArrivalLabel(stop.arrival)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
            FilledButton.tonal(
              onPressed: !_canNavigate(place) || widget.busy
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
                leg?.durationSeconds == null
                    ? 'Navigate'
                    : 'Navigate (${formatDuration(leg?.durationSeconds)})',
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
