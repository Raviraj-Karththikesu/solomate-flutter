import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/solo_services_scope.dart';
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
    if (_stopped) return;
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

/// Requester side: the helper's moving position, route when the helper's
/// navigation sent one, remaining distance and minutes, the estimated arrival
/// and the last update. Updates arrive over the shared real-time channel (with
/// a polling fallback); when they stop the card says so instead of showing an
/// old position as current.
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
  HelpTracking? _tracking;
  bool _failed = false;
  Timer? _poll;
  Timer? _tick;
  StreamSubscription<RealtimeEvent>? _events;
  StreamSubscription<void>? _reconnected;
  bool _joined = false;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      _ticks++;
      if (!_joined || _ticks % 6 == 0) _refresh();
    });
    // Re-render every few seconds so "updated N s ago" and the stale state age.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_events != null) return;
    final connection = context
        .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
        ?.services
        .realtime;
    if (connection is HubRealtimeConnection) _join(connection);
  }

  Future<void> _join(HubRealtimeConnection hub) async {
    try {
      await hub.connect();
      await hub.invoke('JoinHelpTracking', [widget.assignment.assignmentId]);
      _joined = true;
      _events = hub.events
          .where((event) => event.name == 'HelpMeTrackingChanged')
          .listen((_) => _refresh());
      _reconnected = hub.reconnected.listen((_) async {
        try {
          await hub.invoke('JoinHelpTracking', [
            widget.assignment.assignmentId,
          ]);
        } on Object {
          _joined = false;
        }
        _refresh();
      });
    } on Object {
      _joined = false;
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    _events?.cancel();
    _reconnected?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final latest = await widget.repository.tracking(
        widget.assignment.assignmentId,
      );
      if (!mounted) return;
      setState(() {
        _tracking = latest;
        _failed = false;
      });
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  String _clock(DateTime at) {
    final local = at.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');

    return '$hour:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
  }

  String _distance(int meters) =>
      meters >= 1000 ? '${(meters / 1000).toStringAsFixed(1)} km' : '$meters m';

  @override
  Widget build(BuildContext context) {
    final tracking = _tracking;

    if (tracking == null) {
      return _note(
        _failed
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
    final age = DateTime.now().difference(tracking.updatedAt!).inSeconds;
    final stale = tracking.isStale || age > 30;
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
        SizedBox(
          height: 220,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: FlutterMap(
              options: MapOptions(initialCenter: helper, initialZoom: 15),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.solomate.solomate_flutter',
                ),
                if (route.length > 1)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: route,
                        strokeWidth: 5,
                        color: SoloColors.brand,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: helper,
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.directions_walk,
                        color: stale
                            ? const Color(0xFF9E9E9E)
                            : SoloColors.brand,
                        size: 40,
                      ),
                    ),
                  ],
                ),
                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            if (tracking.remainingMeters != null)
              Text(
                'Distance left: ${_distance(tracking.remainingMeters!)}',
                key: const Key('tracking_distance'),
              ),
            if (tracking.remainingSeconds != null)
              Text(
                'About ${(tracking.remainingSeconds! / 60).ceil()} min away',
                key: const Key('tracking_minutes'),
              ),
            if (tracking.estimatedArrival != null)
              Text(
                'Arrives around ${_clock(tracking.estimatedArrival!)}',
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
