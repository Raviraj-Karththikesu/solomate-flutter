import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as g;
import 'package:latlong2/latlong.dart';

import '../../../../app/solo_services_scope.dart';
import '../../../../core/config/maps_config.dart';
import '../../../../core/realtime/realtime_connection.dart';
import '../../../../core/realtime/signalr_realtime_connection.dart';
import '../../domain/help_models.dart';
import '../../infrastructure/help_me_api_repository.dart';
import '../../../../core/theme/solo_colors.dart';
import 'package:solomate_flutter/core/location/location_access.dart';

/// Decodes a Google encoded polyline into points. Pure, so it is unit tested.
List<LatLng> decodePolyline(String encoded) {
  final points = <LatLng>[];
  var index = 0;
  var lat = 0;
  var lng = 0;

  int next() {
    var result = 0;
    var shift = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);

    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  try {
    while (index < encoded.length) {
      lat += next();
      lng += next();
      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
  } on RangeError {
    // A truncated string yields the points decoded so far.
  }

  return points;
}

/// Encodes points as a Google encoded polyline (the inverse of [decodePolyline]).
String encodePolyline(List<LatLng> points) {
  final out = StringBuffer();
  var lastLat = 0;
  var lastLng = 0;

  void put(int value) {
    var v = value < 0 ? ~(value << 1) : value << 1;
    while (v >= 0x20) {
      out.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    out.writeCharCode(v + 63);
  }

  for (final point in points) {
    final lat = (point.latitude * 1e5).round();
    final lng = (point.longitude * 1e5).round();
    put(lat - lastLat);
    put(lng - lastLng);
    lastLat = lat;
    lastLng = lng;
  }

  return out.toString();
}

/// True while the helper's turn-by-turn screen is open; it publishes the
/// position itself (with distance and time left), so the plain sharing pauses.
final helperNavigationActive = ValueNotifier<bool>(false);

/// Helper side: while the assignment is "on the way", sends the device
/// position to the server (at most every few seconds) and stops the moment the
/// assignment moves on, the widget goes away, or the server says tracking is
/// over. Shows the helper plainly that location is being shared.
class HelperLocationSharing extends StatefulWidget {
  const HelperLocationSharing({
    super.key,
    required this.repository,
    required this.assignment,
  });

  final HelpMeApiRepository repository;
  final HelpAssignment assignment;

  @override
  State<HelperLocationSharing> createState() => _HelperLocationSharingState();
}

class _HelperLocationSharingState extends State<HelperLocationSharing> {
  StreamSubscription<Position>? _positions;
  DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
  String _status = 'Starting location sharing...';
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _stop() {
    _stopped = true;
    _positions?.cancel();
    _positions = null;
  }

  Future<void> _start() async {
    try {
      // Asks the standard way and offers Settings when blocked or off.
      await LocationAccessGuide.ensure(
        purpose: 'let the traveler see you coming',
        interactive: true,
      );
      if (!await Geolocator.isLocationServiceEnabled()) {
        _say('Turn on location services so the traveler can see you coming.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _say(
          'Location permission is off, so the traveler cannot see you coming.',
        );
        return;
      }
      if (_stopped) return;

      _positions =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
            _onPosition,
            onError: (Object _) => _say('Your location is not available.'),
          );
    } on Object {
      _say('Your location is not available.');
    }
  }

  void _say(String text) {
    if (mounted) setState(() => _status = text);
  }

  Future<void> _onPosition(Position position) async {
    if (_stopped || helperNavigationActive.value) return;
    final now = DateTime.now();
    if (now.difference(_lastSent) < const Duration(seconds: 3)) return;
    _lastSent = now;

    try {
      await widget.repository.publishTracking(
        assignmentId: widget.assignment.assignmentId,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        headingDegrees: position.heading >= 0 ? position.heading : null,
      );
      _say('Sharing your live location with the traveler.');
    } on Object {
      // The server refuses once the assignment is no longer "on the way".
      _say('Location sharing has stopped.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('helper_sharing_status'),
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          const Icon(Icons.my_location, size: 16, color: Color(0xFF159447)),
          const SizedBox(width: 6),
          Expanded(child: Text(_status, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

/// The helper's latest position for one assignment. Updates arrive over the
/// shared real-time channel (with a polling fallback). Used by the tracking
/// card and by the Helper Matched screen.
class HelpTrackingFeed extends ChangeNotifier {
  HelpTrackingFeed({required this.repository, required this.assignmentId});

  final HelpMeApiRepository repository;
  final String assignmentId;

  HelpTracking? tracking;
  bool failed = false;

  Timer? _poll;
  Timer? _tick;
  StreamSubscription<RealtimeEvent>? _events;
  StreamSubscription<void>? _reconnected;
  bool _joined = false;
  bool _started = false;
  bool _disposed = false;
  int _ticks = 0;

  /// Starts polling and, when a hub connection is available, live updates.
  void start(RealtimeConnection? connection) {
    if (_started) return;
    _started = true;
    refresh();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      _ticks++;
      if (!_joined || _ticks % 6 == 0) refresh();
    });
    // Re-notify every few seconds so "updated N s ago" and the stale state age.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => _notify());
    if (connection is HubRealtimeConnection) _join(connection);
  }

  Future<void> _join(HubRealtimeConnection hub) async {
    try {
      await hub.connect();
      await hub.invoke('JoinHelpTracking', [assignmentId]);
      _joined = true;
      _events = hub.events
          .where((event) => event.name == 'HelpMeTrackingChanged')
          .listen((_) => refresh());
      _reconnected = hub.reconnected.listen((_) async {
        try {
          await hub.invoke('JoinHelpTracking', [assignmentId]);
        } on Object {
          _joined = false;
        }
        refresh();
      });
    } on Object {
      _joined = false;
    }
  }

  Future<void> refresh() async {
    try {
      final latest = await repository.tracking(assignmentId);
      tracking = latest;
      failed = false;
    } on Object {
      failed = true;
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Seconds since the last position, or null without one.
  int? get ageSeconds {
    final at = tracking?.updatedAt;

    return at == null ? null : DateTime.now().difference(at).inSeconds;
  }

  bool get isStale {
    final current = tracking;
    final age = ageSeconds;

    return current != null && (current.isStale || (age != null && age > 30));
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _tick?.cancel();
    _events?.cancel();
    _reconnected?.cancel();
    super.dispose();
  }
}

String helpClock(DateTime at) {
  final local = at.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');

  return '$hour:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
}

String helpDistance(int meters) =>
    meters >= 1000 ? '${(meters / 1000).toStringAsFixed(1)} km' : '$meters m';

/// The helper on a map: Google Maps when a key is configured, otherwise the
/// labelled OpenStreetMap fallback. The camera follows the helper.
class HelperLiveMap extends StatefulWidget {
  const HelperLiveMap({
    super.key,
    required this.helper,
    this.route = const [],
    this.stale = false,
    this.height = 220,
  });

  final LatLng helper;
  final List<LatLng> route;
  final bool stale;
  final double height;

  @override
  State<HelperLiveMap> createState() => _HelperLiveMapState();
}

class _HelperLiveMapState extends State<HelperLiveMap> {
  g.GoogleMapController? _google;
  final MapController _osm = MapController();

  @override
  void didUpdateWidget(HelperLiveMap old) {
    super.didUpdateWidget(old);
    if (old.helper == widget.helper) return;
    final at = widget.helper;
    try {
      if (MapsConfig.hasGoogleKey) {
        _google?.animateCamera(
          g.CameraUpdate.newLatLng(g.LatLng(at.latitude, at.longitude)),
        );
      } else {
        _osm.move(at, _osm.camera.zoom);
      }
    } on Object {
      // The map may not be laid out yet; the next update moves it.
    }
  }

  @override
  void dispose() {
    _google?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final helper = widget.helper;
    final colour = widget.stale
        ? const Color(0xFF9E9E9E)
        : const Color(0xFF075C2C);

    final Widget map;
    if (MapsConfig.hasGoogleKey) {
      final at = g.LatLng(helper.latitude, helper.longitude);
      map = g.GoogleMap(
        key: const Key('helper_google_map'),
        initialCameraPosition: g.CameraPosition(target: at, zoom: 15),
        onMapCreated: (controller) => _google = controller,
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
        markers: {
          g.Marker(
            markerId: const g.MarkerId('helper'),
            position: at,
            infoWindow: const g.InfoWindow(title: 'Your helper'),
            icon: g.BitmapDescriptor.defaultMarkerWithHue(
              widget.stale ? g.BitmapDescriptor.hueYellow : 140,
            ),
          ),
        },
        polylines: {
          if (widget.route.length > 1)
            g.Polyline(
              polylineId: const g.PolylineId('route'),
              points: [
                for (final p in widget.route) g.LatLng(p.latitude, p.longitude),
              ],
              width: 5,
              color: const Color(0xFF075C2C),
            ),
        },
      );
    } else {
      map = FlutterMap(
        mapController: _osm,
        options: MapOptions(initialCenter: helper, initialZoom: 15),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.solomate.solomate_flutter',
          ),
          if (widget.route.length > 1)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: widget.route,
                  strokeWidth: 5,
                  color: const Color(0xFF075C2C),
                ),
              ],
            ),
          MarkerLayer(
            markers: [
              Marker(
                point: helper,
                width: 44,
                height: 44,
                child: Icon(Icons.directions_walk, color: colour, size: 40),
              ),
            ],
          ),
          const RichAttributionWidget(
            attributions: [TextSourceAttribution('OpenStreetMap contributors')],
          ),
        ],
      );
    }

    return SizedBox(
      height: widget.height,
      child: ClipRRect(borderRadius: BorderRadius.circular(14), child: map),
    );
  }
}

/// Requester side: the helper's moving position, route when the helper's
/// navigation sent one, remaining distance and minutes, the estimated arrival
/// and the last update. When updates stop the card says so instead of showing
/// an old position as current.
class HelperTrackingCard extends StatefulWidget {
  const HelperTrackingCard({
    super.key,
    required this.repository,
    required this.assignment,
  });

  final HelpMeApiRepository repository;
  final HelpAssignment assignment;

  @override
  State<HelperTrackingCard> createState() => _HelperTrackingCardState();
}

class _HelperTrackingCardState extends State<HelperTrackingCard> {
  late final HelpTrackingFeed _feed = HelpTrackingFeed(
    repository: widget.repository,
    assignmentId: widget.assignment.assignmentId,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _feed.start(
      context
          .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
          ?.services
          .realtime,
    );
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _feed,
      builder: (context, _) => _content(),
    );
  }

  Widget _content() {
    final tracking = _feed.tracking;

    if (tracking == null) {
      return _note(
        _feed.failed
            ? 'Live tracking is unavailable right now.'
            : 'Waiting for your helper\'s location...',
      );
    }
    if (!tracking.active) {
      return _note('Live tracking has ended.');
    }
    if (!tracking.hasPosition) {
      return _note(
        'Your helper has not shared a location yet.',
        key: const Key('tracking_waiting'),
      );
    }

    final helper = LatLng(tracking.latitude!, tracking.longitude!);
    final age = _feed.ageSeconds ?? 0;
    final stale = _feed.isStale;
    final route = tracking.routePolyline == null
        ? const <LatLng>[]
        : decodePolyline(tracking.routePolyline!);

    return Column(
      key: const Key('helper_tracking_card'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (stale)
          Container(
            key: const Key('tracking_stale'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3CD),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'No recent update from your helper. They may be offline; '
              'the position below is the last one received.',
              style: TextStyle(fontSize: 13),
            ),
          ),
        HelperLiveMap(helper: helper, route: route, stale: stale),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            if (tracking.remainingMeters != null)
              Text(
                'Distance left: ${helpDistance(tracking.remainingMeters!)}',
                key: const Key('tracking_distance'),
              ),
            if (tracking.remainingSeconds != null)
              Text(
                'About ${(tracking.remainingSeconds! / 60).ceil()} min away',
                key: const Key('tracking_minutes'),
              ),
            if (tracking.estimatedArrival != null)
              Text(
                'Arrives around ${helpClock(tracking.estimatedArrival!)}',
                key: const Key('tracking_eta'),
              ),
          ],
        ),
        if (tracking.remainingSeconds == null &&
            tracking.remainingMeters == null)
          Padding(
            padding: EdgeInsets.only(top: 2),
            child: Text(
              'Distance and arrival time appear once your helper starts '
              'turn-by-turn navigation.',
              style: TextStyle(fontSize: 12, color: SoloColors.textMuted),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            age < 5 ? 'Updated just now' : 'Updated ${age}s ago',
            key: const Key('tracking_updated'),
            style: TextStyle(fontSize: 12, color: SoloColors.textMuted),
          ),
        ),
      ],
    );
  }

  Widget _note(String text, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(text, style: const TextStyle(fontSize: 13)),
  );
}
