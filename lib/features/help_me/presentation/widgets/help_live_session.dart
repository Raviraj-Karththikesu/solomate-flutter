import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart' as nav;
import 'package:latlong2/latlong.dart';

import '../../../../shared/widgets/profile_photo_avatar.dart';
import '../../../../core/errors/api_failure.dart';
import '../../../trip_planning/presentation/trip_ui.dart';
import '../../domain/help_models.dart';
import '../../infrastructure/help_me_api_repository.dart';
import '../../infrastructure/device_location.dart';
import '../../../../core/theme/solo_colors.dart';

Color get _green => SoloColors.brand;
const _blue = Color(0xff1976d2);
const _native = !kIsWeb;

LatLng? _point(Object? value) {
  if (value is! Map) return null;
  final lat = value['latitude'];
  final lng = value['longitude'];
  if (lat is! num || lng is! num || !lat.isFinite || !lng.isFinite ||
      lat.abs() > 90 || lng.abs() > 180 || (lat == 0 && lng == 0)) return null;
  return LatLng(lat.toDouble(), lng.toDouble());
}

bool _fresh(Map<String, Object?>? value) {
  final expiry = DateTime.tryParse(value?['expiresAt']?.toString() ?? '');
  return _point(value) != null && expiry != null && expiry.isAfter(DateTime.now());
}

String _distance(num meters) => meters >= 1000
    ? '${(meters / 1000).toStringAsFixed(1)} km' : '${meters.round()} m';

double _between(LatLng a, LatLng b) => Geolocator.distanceBetween(
  a.latitude, a.longitude, b.latitude, b.longitude,
);

class _SessionMap extends StatelessWidget {
  const _SessionMap({super.key, required this.center, this.you, this.other, this.otherLabel = 'Helper', this.youLabel = 'You', this.areas = const [], this.height = 250});
  final LatLng center;
  final LatLng? you, other;
  final String otherLabel, youLabel;
  final List<LatLng> areas;
  final double height;

  @override
  Widget build(BuildContext context) {
    final points = [if (you != null) you!, if (other != null) other!, ...areas];
    return SizedBox(height: height, child: ClipRRect(borderRadius: BorderRadius.circular(14),
      child: FlutterMap(
        options: MapOptions(initialCenter: center, initialZoom: areas.isEmpty ? 15 : 11,
          initialCameraFit: points.length > 1 ? CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(46), maxZoom: areas.isEmpty ? 16 : 12) : null),
        children: [
          TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'lk.solomate.traveler'),
          if (areas.isNotEmpty) CircleLayer(circles: [for (final a in areas) CircleMarker(point: a, radius: 1600, useRadiusInMeter: true, color: _green.withValues(alpha: .16), borderColor: _green, borderStrokeWidth: 1.5)]),
          MarkerLayer(markers: [
            if (you != null) Marker(point: you!, width: 66, height: 54, child: _Pin(color: _blue, label: youLabel)),
            if (other != null) Marker(point: other!, width: 100, height: 54, child: _Pin(color: _green, label: otherLabel)),
          ]),
          const RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap contributors')]),
        ],
      ),
    ));
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(Icons.location_on, color: color, size: 33),
    Flexible(child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), color: SoloColors.surface,
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11)))),
  ]);
}

/// Before acceptance: only matching-eligible helpers, rounded distance and voluntarily shared coarse cells.
class NearbyHelpMap extends StatefulWidget {
  const NearbyHelpMap({super.key, required this.repository, required this.requestId});
  final HelpMeApiRepository repository;
  final String requestId;
  @override
  State<NearbyHelpMap> createState() => _NearbyHelpMapState();
}
class _NearbyHelpMapState extends State<NearbyHelpMap> {
  Timer? _timer;
  Map<String, Object?>? _data;
  bool _loading = false, _failed = false;
  @override
  void initState() { super.initState(); unawaited(_load()); _timer = Timer.periodic(const Duration(seconds: 6), (_) => unawaited(_load())); }
  @override
  void dispose() { _timer?.cancel(); super.dispose(); }
  Future<void> _load() async {
    if (_loading || !mounted) return;
    _loading = true;
    try {
      final data = await widget.repository.nearbyMap(widget.requestId).timeout(const Duration(seconds: 10));
      if (mounted) setState(() { _data = data; _failed = false; });
    } catch (_) { if (mounted) setState(() { _data = null; _failed = true; }); }
    finally { _loading = false; }
  }
  @override
  Widget build(BuildContext context) {
    final center = _point(_data?['center']);
    final raw = _data?['helpers'];
    final helpers = raw is List ? raw.whereType<Map>().toList() : <Map>[];
    final areas = <LatLng>{for (final h in helpers) if (_point(h['area']) != null) _point(h['area'])!}.toList();
    final colors = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 14),
      Row(children: [const Expanded(child: AppText('Available helpers nearby', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))), IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh helpers')]),
      if (_failed) Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: colors.errorContainer, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, color: colors.onErrorContainer, size: 20),
          const SizedBox(width: 8),
          Expanded(child: AppText('Helper map is temporarily unavailable. Use refresh to try again.', style: TextStyle(color: colors.onErrorContainer))),
        ]),
      )
      else if (_data == null) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 6),
        const AppText('Loading nearby helpers…'),
      ]
      else ...[
        if (center != null) _SessionMap(key: ValueKey('$center:${areas.join(',')}'), center: center, you: center, youLabel: 'Request point', areas: areas, height: 210),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.location_on, color: _blue, size: 18),
          const SizedBox(width: 6),
          Expanded(child: Text('Your selected request point', style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant))),
        ]),
        const SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.shield_outlined, color: colors.primary, size: 18),
          const SizedBox(width: 6),
          Expanded(child: Text('Shaded areas are approximate, not helper GPS pins. Only the assigned pair can share precise live locations.', style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant))),
        ]),
        if (helpers.isEmpty) Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.person_search, color: colors.primary, size: 24),
            const SizedBox(width: 10),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppText('No eligible helper found yet', style: TextStyle(fontWeight: FontWeight.w700)),
              SizedBox(height: 4),
              AppText('We are still searching.', style: TextStyle(fontSize: 13)),
            ])),
          ]),
        ),
        for (final h in helpers.take(12)) ListTile(contentPadding: EdgeInsets.zero,
          leading: ProfilePhotoAvatar(travelerId: h['helperUserId']?.toString(), radius: 20, backgroundColor: const Color(0xffe4efe7), child: Icon(Icons.person, color: _green)),
          title: Text(h['displayName']?.toString() ?? 'Helper'),
          subtitle: Text(h['approximateDistanceKm'] is num ? 'Within ${(h['approximateDistanceKm'] as num).toStringAsFixed(1)} km · approximate' : 'Available nearby'),
        ),
      ],
    ]);
  }
}

/// Requester controls whether their live GPS is visible to the assigned helper.
/// The same explicit opt-in allows the helper to route with Google's SDK.
class RequesterLivePanel extends StatefulWidget {
  const RequesterLivePanel({super.key, required this.repository, required this.assignment, required this.active});
  final HelpMeApiRepository repository;
  final HelpAssignment assignment;
  final bool active;
  @override
  State<RequesterLivePanel> createState() => _RequesterLivePanelState();
}
class _RequesterLivePanelState extends State<RequesterLivePanel> with WidgetsBindingObserver {
  Timer? _timer;
  bool _sharing = false, _busy = false, _foreground = true, _stopping = false;
  Future<void>? _work;
  Map<String, Object?>? _own;
  HelpTracking? _helper;
  String? _message;
  bool get _visible => mounted && widget.active && _foreground &&
      DefaultTabController.maybeOf(context)?.index == 0 && (ModalRoute.of(context)?.isCurrent ?? true);
  String get _id => widget.assignment.assignmentId;
  @override
  void initState() {
    super.initState(); WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) unawaited(_tick()); });
    _timer = Timer.periodic(const Duration(seconds: 5), (_) { if (mounted && _visible) setState(() {}); unawaited(_tick()); });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (!_foreground) unawaited(_stop());
  }
  @override
  void didUpdateWidget(covariant RequesterLivePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active || widget.assignment.status > 2) unawaited(_stop());
  }
  Future<void> _stop() async {
    if (_stopping || !_sharing) return;
    _sharing = false; _stopping = true; _own = null;
    if (mounted) setState(() {});
    try { await _work; } catch (_) {}
    try { await widget.repository.shareRequesterPosition(_id, enabled: false).timeout(const Duration(seconds: 6)); } catch (_) { /* short server lease expires */ }
    _stopping = false;
    if (mounted) setState(() {});
  }
  @override
  void dispose() {
    _timer?.cancel(); WidgetsBinding.instance.removeObserver(this);
    final wasSharing = _sharing; _sharing = false;
    final repo = widget.repository; final id = _id; final pending = _work;
    if (wasSharing) unawaited(() async { try { await pending; } catch (_) {} try { await repo.shareRequesterPosition(id, enabled: false).timeout(const Duration(seconds: 6)); } catch (_) {} }());
    super.dispose();
  }
  Future<void> _enable() async {
    if (_stopping || _sharing || _busy) return;
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const AppText('Share live location?'),
      content: const Text('Only your assigned helper can see your live GPS. Allow the helper to send the point to Google Navigation for road directions. The app also uses map tiles to display locations. Sharing stops when you turn it off, leave this screen or the assistance ends.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const AppText('Not now')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Share & allow navigation'))]));
    if (yes != true || !_visible) return;
    setState(() { _sharing = true; _message = 'Getting your location…'; });
    await _tick();
  }
  Future<void> _tick() async {
    if (!mounted) return;
    if (!_visible) { await _stop(); return; }
    if (_busy || _stopping) return;
    _busy = true;
    final work = _update(); _work = work;
    try { await work; } finally { _busy = false; }
  }
  Future<void> _update() async {
    try {
      if (_sharing) {
        final fix = await const GeolocatorLocationProvider().current();
        if (!_visible || !_sharing) return;
        if (!fix.hasFix) { setState(() => _message = 'GPS unavailable. Enable location and try again.'); }
        else {
          await widget.repository.shareRequesterPosition(_id, enabled: true, latitude: fix.latitude, longitude: fix.longitude, accuracy: fix.accuracyMeters, capturedAt: fix.capturedAt).timeout(const Duration(seconds: 8));
          if (!_visible || !_sharing) return;
          _own = await widget.repository.requesterPosition(_id).timeout(const Duration(seconds: 8));
          _message = 'Sharing with your assigned helper';
        }
      }
      final helper = await widget.repository.tracking(_id).timeout(const Duration(seconds: 8));
      if (mounted && _visible) setState(() { _helper = helper; });
    } catch (error) { if (mounted) setState(() { _helper = null; _message = error is ApiFailure ? 'Location update: ${error.userMessage} [${error.code ?? error.kind.name}]' : 'Connection or GPS unavailable. Retrying while this screen is open.'; }); }
  }
  @override
  Widget build(BuildContext context) {
    final own = _sharing && _fresh(_own) ? _point(_own) : null;
    final h = _helper;
    final helper = h != null && h.hasPosition && !h.isStale && DateTime.now().difference(h.updatedAt!).inSeconds < 30 ? LatLng(h.latitude!, h.longitude!) : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 8),
      const AppText('Live assistance', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      if (own != null || helper != null) _SessionMap(key: ValueKey('requester_${own != null}_${helper != null}'), center: own ?? helper!, you: own, other: helper),
      const SizedBox(height: 6),
      if (own != null && helper != null) Text('About ${_distance(_between(own, helper))} apart · straight-line estimate'),
      if (helper != null && h?.remainingMeters != null) Text('Road distance: ${_distance(h!.remainingMeters!)}'),
      if (helper != null && h?.remainingSeconds != null) Text('Estimated arrival: ${(h!.remainingSeconds! / 60).ceil()} min'),
      if (helper == null) const Text('Waiting for a fresh helper location.'),
      if (helper != null) Text('Helper updated ${DateTime.now().difference(h!.updatedAt!).inSeconds.clamp(0, 30)}s ago', style: const TextStyle(fontSize: 12)),
      if (_message != null) Text(_message!, style: const TextStyle(fontSize: 12)),
      const SizedBox(height: 6),
      SizedBox(width: double.infinity, child: _sharing
        ? OutlinedButton.icon(onPressed: _stopping ? null : _stop, icon: const Icon(Icons.location_off), label: const AppText('Stop sharing'))
        : FilledButton.icon(onPressed: _stopping ? null : _enable, icon: const Icon(Icons.my_location), label: const AppText('Share live location with helper'))),
    ]);
  }
}

/// Helper publishes GPS and SDK progress while this route is in the foreground.
/// The road destination is a consented snapshot. Movement or revocation stops
/// native guidance rather than silently following a moving person.
class HelpJourneyScreen extends StatefulWidget {
  const HelpJourneyScreen({super.key, required this.repository, required this.assignment});
  final HelpMeApiRepository repository;
  final HelpAssignment assignment;
  @override
  State<HelpJourneyScreen> createState() => _HelpJourneyScreenState();
}
class _HelpJourneyScreenState extends State<HelpJourneyScreen> with WidgetsBindingObserver {
  Timer? _timer;
  bool _foreground = true, _closed = false, _checking = false, _publishing = false, _busy = false, _owns = false, _ready = false, _running = false, _viewStarted = false;
  bool _arrived = false;
  Future<void> _nativeWork = Future<void>.value();
  Future<void>? _shutdown;
  HelpAssignment? _assignment;
  Map<String,Object?>? _requester;
  LatLng? _fixed, _own;
  DateTime? _verified, _publishedAt;
  Completer<void>? _firstFix;
  StreamSubscription<nav.RoadSnappedLocationUpdatedEvent>? _roadLocation;
  String? _verifyError, _gpsError;
  int? _meters, _seconds;
  String _status = 'Getting current location…';
  String? _error;
  StreamSubscription<nav.RemainingTimeOrDistanceChangedEvent>? _remaining;
  StreamSubscription<nav.OnArrivalEvent>? _arrival;
  nav.NavigationTravelMode _mode = nav.NavigationTravelMode.walking;
  String get _id => widget.assignment.assignmentId;
  bool get _android => _native && defaultTargetPlatform == TargetPlatform.android;
  bool get _valid => mounted && !_closed && _foreground && _assignment?.status == 2 && _verified != null && DateTime.now().difference(_verified!) < const Duration(seconds: 15);
  bool get _gpsFresh => _publishedAt != null && DateTime.now().difference(_publishedAt!) < const Duration(seconds: 30);
  bool get _routeAllowed => _valid && _gpsFresh && _fresh(_requester) && _requester?['allowGoogleNavigation'] == true;
  @override
  void initState() {
    super.initState(); WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) unawaited(_tick()); });
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if ((_ready || _owns || _busy) && !_routeAllowed) {
        unawaited(_stop('Location permission, GPS or assistance connection expired. Return to Help Me and retry.'));
        return;
      }
      if (mounted && !_closed) setState(() {});
      unawaited(_tick());
    });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      _foreground = false; unawaited(_stop('Navigation paused because the app left the foreground.'));
    } else if (state == AppLifecycleState.resumed) { _foreground = true; }
  }
  String _problem(String stage, Object error) {
    if (error is ApiFailure) {
      final code = error.code ?? error.kind.name;
      final http = error.statusCode == null ? '' : ' (HTTP ${error.statusCode})';
      debugPrint('HelpMe $stage: $code$http');
      return '$stage: ${error.userMessage} [$code$http]';
    }
    if (error is TimeoutException) return '$stage timed out. Retrying…';
    debugPrint('HelpMe $stage: ${error.runtimeType}');
    return '$stage could not finish. Check your connection and retry.';
  }

  Future<void> _tick() async {
    if (_closed || !_foreground || _checking || !mounted) return;
    _checking = true;
    var stage = 'Verify assistance';
    try {
      final a = await widget.repository.assignment(_id).timeout(const Duration(seconds: 7));
      if (!mounted || _closed || !_foreground) return;
      if (a.status != 2) { unawaited(_stop('Assistance is no longer on the way.')); return; }
      stage = 'Read requester GPS';
      final peer = await widget.repository.requesterPosition(_id).timeout(const Duration(seconds: 7));
      if (!mounted || _closed || !_foreground) return;
      setState(() { _assignment = a; _requester = peer; _verified = DateTime.now(); _verifyError = null; });
      // A fresh consented position is sufficient. Do not fetch the older request destination.
      final point = _point(peer);
      if (_fixed != null && (!_routeAllowed || point == null || _between(_fixed!, point) > 75)) {
        unawaited(_stop('The requester moved or stopped sharing. Return to Help Me to confirm a new route.')); return;
      }
      unawaited(_publish());
    } catch (error) {
      if (!mounted || _closed) return;
      final message = _problem(stage, error);
      setState(() { _verified = null; _requester = null; _verifyError = message; });
      if (_ready || _owns || _busy) unawaited(_stop(message));
    } finally { _checking = false; }
  }

  Future<void> _publish() async {
    if (_publishing || !_valid) return;
    _publishing = true;
    try {
      final fix = await const GeolocatorLocationProvider().current();
      if (!_valid) return;
      if (!fix.hasFix) {
        setState(() { _gpsError = 'Your GPS: ${fix.problem?.name ?? 'unavailable'}. Check location permission.'; });
        return;
      }
      final captured = fix.capturedAt;
      if (captured == null || DateTime.now().difference(captured).abs() > const Duration(seconds: 30)) {
        setState(() => _gpsError = 'Waiting for a fresh GPS fix.'); return;
      }
      final position = LatLng(fix.latitude!, fix.longitude!);
      setState(() => _own = position);
      await widget.repository.publishTracking(assignmentId: _id, latitude: position.latitude, longitude: position.longitude,
        accuracyMeters: fix.accuracyMeters, remainingMeters: _running ? _meters : null, remainingSeconds: _running ? _seconds : null).timeout(const Duration(seconds: 7));
      if (_valid) setState(() { _publishedAt = DateTime.now(); _gpsError = null; });
    } catch (error) {
      if (mounted && !_closed) setState(() => _gpsError = _problem('Publish helper GPS', error));
      if (error is ApiFailure && (error.kind == ApiErrorKind.forbidden || error.kind == ApiErrorKind.unauthorized || error.code == 'INVALID_STATE' || error.code == 'NOT_FOUND')) {
        if (mounted && !_closed) {
          setState(() => _publishedAt = null);
          if (_ready || _owns || _busy) unawaited(_stop(_gpsError ?? 'Assistance access ended.'));
        }
      }
    } finally { _publishing = false; }
  }
  Future<void> _release() async {
    try { await _remaining?.cancel(); } catch (_) {}
    try { await _arrival?.cancel(); } catch (_) {}
    try { await _roadLocation?.cancel(); } catch (_) {}
    _roadLocation = null;
    if (!_owns) return;
    try { await nav.GoogleMapsNavigator.stopGuidance(); } catch (_) {}
    try { await nav.GoogleMapsNavigator.clearDestinations(); } catch (_) {}
    try { await nav.GoogleMapsNavigator.cleanup(); _owns = false; } catch (_) {}
  }
  Future<void> _stop(String reason) {
    if (_shutdown != null) return _shutdown!;
    _closed = true; _timer?.cancel();
    final first = _firstFix; if (first != null && !first.isCompleted) first.complete();
    if (mounted) setState(() { _ready = false; _running = false; _error = reason; });
    _shutdown = _nativeWork.then((_) => _release(), onError: (Object _, StackTrace __) => _release());
    return _shutdown!;
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this); _timer?.cancel(); _closed = true;
    final first = _firstFix; if (first != null && !first.isCompleted) first.complete();
    if (_shutdown == null) unawaited(_nativeWork.then((_) => _release(), onError: (Object _, StackTrace __) => _release()));
    super.dispose();
  }
  Future<void> _start() async {
    if (!_routeAllowed || _busy || !_android || _own == null) return;
    final accuracy = _requester?['accuracyMeters'];
    if (accuracy is! num || accuracy > 100) {
      final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Low destination accuracy'), content: const Text('Confirm the help location with the requester before traveling. Continue to the estimated point?'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const AppText('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const AppText('Continue'))]));
      if (yes != true || !_routeAllowed) return;
    }
    setState(() { _busy = true; _error = null; });
    _nativeWork = _initialize(); await _nativeWork;
    if (mounted && !_closed) setState(() => _busy = false);
  }
  Future<void> _initialize() async {
    try {
      if (await nav.GoogleMapsNavigator.isInitialized()) { if (mounted && !_closed) setState(() => _error = 'Stop the other navigation session first.'); return; }
      if (!await nav.GoogleMapsNavigator.areTermsAccepted()) {
        if (!_routeAllowed) return;
        await nav.GoogleMapsNavigator.showTermsAndConditionsDialog('SoloMate Navigation', 'SoloMate');
        if (!await nav.GoogleMapsNavigator.areTermsAccepted()) return;
      }
      if (!_routeAllowed) return;
      _fixed = _point(_requester);
      await nav.GoogleMapsNavigator.initializeNavigationSession(taskRemovedBehavior: nav.TaskRemovedBehavior.quitService);
      _owns = true;
      if (!_routeAllowed) { await _release(); _fixed = null; return; }
      _firstFix = Completer<void>();
      _roadLocation = await nav.GoogleMapsNavigator.setRoadSnappedLocationUpdatedListener((event) {
        final first = _firstFix;
        if (first != null && !first.isCompleted && event.location.latitude.isFinite && event.location.longitude.isFinite) first.complete();
      });
      if (!_routeAllowed) { await _release(); _fixed = null; return; }
      _remaining = nav.GoogleMapsNavigator.setOnRemainingTimeOrDistanceChangedListener((event) {
        if (!mounted || _closed) return;
        final meters = event.remainingDistance; final seconds = event.remainingTime;
        setState(() { _meters = meters.isFinite && meters >= 0 ? meters.round() : null; _seconds = seconds.isFinite && seconds >= 0 ? seconds.round() : null; });
      }, remainingTimeThresholdSeconds: 5, remainingDistanceThresholdMeters: 10);
      _arrival = nav.GoogleMapsNavigator.setOnArrivalListener((event) { if (mounted && !_closed) setState(() => _arrived = true); });
      if (mounted && !_closed) setState(() { _ready = true; _status = 'Acquiring GPS location…'; });
    } catch (_) { await _release(); _fixed = null; if (mounted && !_closed) setState(() => _error = 'Navigation SDK unavailable. Check GPS and the existing Trip Planning SDK configuration.'); }
  }
  void _view(nav.GoogleNavigationViewController controller) {
    if (_viewStarted || !_routeAllowed || _fixed == null) return;
    _viewStarted = true; _nativeWork = _nativeWork.then((_) => _guide(controller));
  }
  Future<void> _guide(nav.GoogleNavigationViewController controller) async {
    try {
      if (!_routeAllowed) return;
      await controller.setMyLocationEnabled(true);
      await _firstFix!.future.timeout(const Duration(seconds: 45));
      if (!_routeAllowed) return;
      if (mounted) setState(() => _status = 'Calculating road route…');
      final point = _fixed!;
      final destinations = nav.Destinations(waypoints: [nav.NavigationWaypoint.withLatLngTarget(title: 'Help requester', target: nav.LatLng(latitude: point.latitude, longitude: point.longitude))], displayOptions: nav.NavigationDisplayOptions(showDestinationMarkers: true), routingOptions: nav.RoutingOptions(travelMode: _mode));
      nav.NavigationRouteStatus? status;
      for (var attempt = 0; attempt < 5 && _routeAllowed; attempt++) {
        status = await nav.GoogleMapsNavigator.setDestinations(destinations);
        if (status == nav.NavigationRouteStatus.statusOk || status != nav.NavigationRouteStatus.locationUnavailable) break;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      if (!_routeAllowed) return;
      if (status != nav.NavigationRouteStatus.statusOk) { unawaited(_stop('No road route available. Reopen and try another travel mode.')); return; }
      await nav.GoogleMapsNavigator.setAudioGuidance(nav.NavigationAudioGuidanceSettings(guidanceType: nav.NavigationAudioGuidanceType.alertsAndGuidance));
      if (!_routeAllowed) return;
      await controller.setNavigationUIEnabled(true);
      if (!_routeAllowed) return;
      await nav.GoogleMapsNavigator.startGuidance();
      if (!_routeAllowed) return;
      await controller.followMyLocation(nav.CameraPerspective.tilted);
      if (_routeAllowed) setState(() { _running = true; _status = 'Live guidance active'; });
    } catch (error) { if (mounted && !_closed) unawaited(_stop(error is TimeoutException ? 'GPS fix unavailable. Move to an open area and retry.' : 'Could not start native guidance. Check GPS and the Google Navigation SDK.')); }
  }
  Future<void> _markArrived() async {
    if (!_valid || _busy) return;
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const AppText('Confirm arrival'), content: const AppText('Have you reached the requester?'), actions: [TextButton(onPressed: () => Navigator.pop(c,false), child: const AppText('Not yet')), FilledButton(onPressed: () => Navigator.pop(c,true), child: const AppText('I have arrived'))]));
    if (yes != true || !_valid) return;
    setState(() => _busy = true);
    try {
      final latest = await widget.repository.assignment(_id);
      if (latest.status != 2) throw StateError('Not active');
      await widget.repository.markProgress(latest, 'ARRIVED');
      await _stop('Arrival confirmed.');
      if (mounted) await _back();
    } catch (_) { if (mounted && !_closed) setState(() { _busy = false; _error = 'Could not confirm arrival. Refresh and retry.'; }); }
  }
  bool _allowPop = false, _leaving = false;
  Future<void> _back() async {
    if (_leaving) return;
    _leaving = true;
    await _stop('Navigation stopped.');
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) Navigator.of(context).pop(); });
  }
  @override
  Widget build(BuildContext context) {
    final peer = _fresh(_requester) ? _point(_requester) : null;
    final message = _closed ? (_error ?? 'Navigation stopped.')
        : _ready ? _status
        : _verifyError ?? _gpsError ?? _error ??
          (peer == null ? 'Waiting for requester to share live location.'
            : !_gpsFresh ? 'Getting your GPS location…'
            : _requester?['allowGoogleNavigation'] != true ? 'Waiting for permission to navigate.'
            : _android ? 'Ready to navigate' : 'Live assistance map');
    return PopScope(canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) { if (!didPop) unawaited(_back()); },
      child: Theme(data: tripPlanningTheme(context), child: Scaffold(
        appBar: AppBar(title: const AppText('SoloMate | Live Navigation', style: TextStyle(fontSize: 18)),
          leading: IconButton(onPressed: _leaving ? null : _back, icon: const Icon(Icons.arrow_back))),
        body: SafeArea(child: Column(children: [
          Padding(padding: const EdgeInsets.all(12), child: Row(children: [
            Icon(Icons.navigation, color: tripGreen), const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const AppText('Help requester', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Text(message),
            ])),
          ])),
          if (!_closed && (_busy || (_ready && !_running))) const LinearProgressIndicator(),
          Expanded(child: _closed ? Center(child: Icon(Icons.map_outlined, size: 72, color: tripGreen))
            : _ready ? nav.GoogleMapsNavigationView(onViewCreated: _view, initialNavigationUIEnabledPreference: nav.NavigationUIEnabledPreference.disabled)
            : (peer != null || _own != null) ? LayoutBuilder(builder: (context, constraints) => _SessionMap(
                key: ValueKey('helper_${_own != null}_${peer != null}'), center: peer ?? _own!, you: _own, other: peer,
                otherLabel: 'Requester', height: constraints.maxHeight))
            : Center(child: Icon(Icons.map_outlined, size: 72, color: tripGreen))),
          Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            if (_running) Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Text('Remaining: ${_meters == null ? '—' : _distance(_meters!)}'),
              Text('Live ETA: ${_seconds == null ? '—' : '${(_seconds! / 60).ceil()} min'}'),
            ]) else if (!_closed && peer != null && _own != null)
              Text('About ${_distance(_between(_own!, peer))} apart · straight-line estimate'),
            if (_arrived && !_closed) const Text('Navigation reports arrival. Confirm when you reach the requester.'),
            if (!_closed && !_ready && !_busy) ...[
              if (peer == null) const Text('Ask the requester to tap Share live location with helper.'),
              if (_android) ...[
                DropdownButton<nav.NavigationTravelMode>(value: _mode, isExpanded: true, items: const [
                  DropdownMenuItem(value: nav.NavigationTravelMode.walking, child: AppText('Walking')),
                  DropdownMenuItem(value: nav.NavigationTravelMode.driving, child: AppText('Driving')),
                  DropdownMenuItem(value: nav.NavigationTravelMode.cycling, child: AppText('Cycling')),
                ], onChanged: (value) { if (value != null) setState(() => _mode = value); }),
                TripActionButton(label: 'Start navigation', onPressed: _routeAllowed && _own != null ? _start : null),
              ] else const Text('Use the Android app for turn-by-turn navigation. This web screen shares your GPS.'),
              if (!_routeAllowed) OutlinedButton(onPressed: _checking ? null : _tick, child: const Text('Retry location')),
              if (_gpsError != null) TextButton(onPressed: () { Geolocator.openLocationSettings(); }, child: const AppText('Location settings')),
            ],
            const SizedBox(height: 8),
            if (!_closed && _valid && !_busy) OutlinedButton(onPressed: _markArrived, child: const AppText('I have arrived')),
            TripActionButton(label: _closed ? 'Back to Help Me' : 'Stop navigation', onPressed: _leaving ? null : _back),
          ])),
        ])),
      )),
    );
  }
}
