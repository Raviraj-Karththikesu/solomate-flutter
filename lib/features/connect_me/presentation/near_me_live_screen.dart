import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../shared/state/loadable.dart' show failureOf;
import '../../../shared/api/uuid.dart';
import '../../../shared/widgets/profile_photo_avatar.dart';
import '../domain/connect_models.dart';
import '../domain/near_me_live_traveler.dart';
import '../infrastructure/connect_me_api_repository.dart';
import 'traveler_profile_screen.dart';
import 'near_me_meeting_screen.dart';
import 'package:solomate_flutter/core/location/location_access.dart';

/// Foreground-only precise sharing. It is deliberately off on each new visit.
class NearMeLiveScreen extends StatefulWidget {
  const NearMeLiveScreen({super.key, required this.repository, required this.myUserId});
  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  State<NearMeLiveScreen> createState() => _NearMeLiveScreenState();
}

class _NearMeLiveScreenState extends State<NearMeLiveScreen> with WidgetsBindingObserver {
  // PNG bytes are supported on Android and web; hue markers are not supported on web.
  static final BitmapDescriptor _myMarkerIcon = BitmapDescriptor.bytes(
    base64Decode(
      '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'
    ),
    width: 32, height: 44,
  );
  static final BitmapDescriptor _travelerMarkerIcon = BitmapDescriptor.bytes(
    base64Decode(
      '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'
    ),
    width: 32, height: 44,
  );

  final ScrollController _scroll = ScrollController();
  GoogleMapController? _map;
  Position? _position;
  List<NearMeLiveTraveler> _travelers = const [];
  Timer? _timer;
  Timer? _freshnessTimer;
  Future<void>? _pending;
  String? _session;
  String? _error;
  String? _selectedTravelerId;
  double _radiusKm = 10;
  bool _starting = false;
  bool _stopping = false;
  bool _disposed = false;
  int _generation = 0;
  bool get _active => !_disposed && mounted;
  bool get _sharing => _session != null;
  bool get _foreground {
    final state = WidgetsBinding.instance.lifecycleState;
    // On web, inactive can mean a visible tab without keyboard focus.
    // Hidden, paused and detached states still revoke sharing.
    return state == null || state == AppLifecycleState.resumed ||
        (kIsWeb && state == AppLifecycleState.inactive);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_active) { unawaited(_refresh(locate: true)); unawaited(_pollMeetings()); }
    });
    _freshnessTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_active && _foreground && _travelers.isNotEmpty) {
        setState(() {
          _travelers = _travelers.where((person) => person.isFresh).toList();
          if (!_travelers.any((person) => person.userId == _selectedTravelerId)) {
            _selectedTravelerId = null;
          }
        });
      }
    });
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!_active || !_foreground) return;
      if (_position != null || _sharing) unawaited(_refresh());
      unawaited(_pollMeetings());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_stop());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _freshnessTimer?.cancel();
    unawaited(_stop());
    _map?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<Position> _fix({required bool askPermission}) async {
    if (!kIsWeb) {
      // Asks the standard way and offers Settings when blocked or off.
      await LocationAccessGuide.ensure(
        purpose: 'share your live location in Near Me',
        interactive: askPermission,
      );
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Turn on Location in your device settings.');
      }
      var permission = await Geolocator.checkPermission();

      if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) {
        throw StateError('Allow location access in your device settings.');
      }
    }
    final LocationSettings settings = kIsWeb
        ? WebSettings(
            accuracy: LocationAccuracy.best,
            maximumAge: Duration.zero,
            timeLimit: Duration(seconds: askPermission ? 30 : 20),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          );
    final Position fix;
    try {
      fix = await Geolocator.getCurrentPosition(locationSettings: settings);
    } on TimeoutException {
      throw StateError(kIsWeb
          ? 'Browser location timed out. Check location permission and try Locate me again.'
          : 'Location timed out. Try Locate me again.');
    } on PermissionDeniedException {
      throw StateError(kIsWeb
          ? 'Location permission denied. Allow Location for this site in browser settings.'
          : 'Allow location access in your device settings.');
    } on PositionUpdateException {
      throw StateError(kIsWeb
          ? 'Browser could not obtain a location. Check Windows location services, Wi-Fi and browser permissions.'
          : 'A usable location could not be obtained.');
    }
    if (kDebugMode) {
      debugPrint('[SoloNearMe] ${kIsWeb ? 'web' : 'mobile'} location accuracy=${fix.accuracy.toStringAsFixed(0)}m');
    }
    if (!fix.latitude.isFinite || !fix.longitude.isFinite ||
        fix.latitude.abs() > 90 || fix.longitude.abs() > 180 ||
        !fix.accuracy.isFinite || fix.accuracy < 0 || fix.accuracy > 10000) {
      if (kIsWeb && fix.accuracy.isFinite && fix.accuracy > 10000) {
        throw StateError('Browser location is too approximate (±${(fix.accuracy / 1000).toStringAsFixed(1)} km). Enable location services and Wi-Fi, then retry. Your location has not been shared.');
      }
      throw StateError('A usable location could not be obtained.');
    }
    return fix;
  }

  String _message(Object error) => error is StateError ? error.message.toString() : failureOf(error).userMessage;

  Future<void> _center() async {
    final p = _position;
    if (p != null && _map != null) {
      try { await _map!.animateCamera(CameraUpdate.newLatLngZoom(LatLng(p.latitude, p.longitude), 14)); }
      catch (_) { /* Map may have been disposed during navigation. */ }
    }
  }

  Future<void> _start() async {
    if (_starting || _stopping || _sharing || _pending != null || !_foreground) return;
    final generation = ++_generation;
    setState(() { _starting = true; _error = null; });
    try {
      final fix = await _fix(askPermission: true);
      if (!_active || generation != _generation || !_foreground) return;
      final current = await widget.repository.discoveryPreferences();
      if (!_active || generation != _generation || !_foreground) return;
      if (!current.discoveryEnabled) {
        throw StateError('Enable discovery in Connect Me before sharing your location.');
      }
      if (!current.nearMeEnabled) {
        await widget.repository.setDiscoveryPreferences(DiscoveryPreferences(
          discoveryEnabled: current.discoveryEnabled,
          showOnlineStatus: current.showOnlineStatus,
          nearMeEnabled: true,
        ));
      }
      if (!_active || generation != _generation || !_foreground) return;
      setState(() { _position = fix; _session = newUuid(); });
      unawaited(_center());
      await _refresh(firstFix: fix);
    } on Object catch (error) {
      if (_active && generation == _generation) setState(() { _error = _message(error); });
    } finally {
      if (_active && generation == _generation) setState(() { _starting = false; });
    }
  }

  Future<void> _refresh({bool locate = false, Position? firstFix}) {
    if (!_active || !_foreground || _stopping || _pending != null) return Future<void>.value();
    if (_starting && firstFix == null) return Future<void>.value();
    final generation = _generation;
    final session = _session;
    final job = _doRefresh(generation, session, locate, firstFix);
    _pending = job;
    if (_active) setState(() {});
    return job.whenComplete(() {
      if (identical(_pending, job)) _pending = null;
      if (_active) setState(() {});
    });
  }

  Future<void> _doRefresh(int generation, String? session, bool locate, Position? firstFix) async {
    var obtainedFix = false;
    try {
      final fix = firstFix ?? await _fix(askPermission: locate);
      obtainedFix = true;
      if (!_active || generation != _generation || !_foreground) return;
      final center = _position == null || locate;
      setState(() { _position = fix; _error = null; });
      if (center) unawaited(_center());
      if (session == null) return; // Own marker stays on the device.
      if (kDebugMode) debugPrint('[SoloNearMe] ${kIsWeb ? 'web' : 'mobile'} sharing=true radius=${_radiusKm.toInt()}km');
      final people = await widget.repository.updateNearMeLive(
        sessionId: session, latitude: fix.latitude, longitude: fix.longitude,
        accuracyMeters: fix.accuracy, radiusKm: _radiusKm,
      );
      if (!_active || generation != _generation || !_foreground) return;
      if (kDebugMode) {
        final visibleCount = people.where((p) => p.isFresh && p.userId != widget.myUserId).length;
        debugPrint('[SoloNearMe] ${kIsWeb ? 'web' : 'mobile'} server=${people.length} visible=$visibleCount');
      }
      setState(() {
        _travelers = people.where((p) => p.isFresh && p.userId != widget.myUserId).toList();
        if (!_travelers.any((person) => person.userId == _selectedTravelerId)) {
          _selectedTravelerId = null;
        }
      });
    } on Object catch (error) {
      if (!_active || generation != _generation) return;
      if (kDebugMode) debugPrint('[SoloNearMe] ${kIsWeb ? 'web' : 'mobile'} ${obtainedFix ? 'API' : 'location'} failed: ${error.runtimeType}');
      setState(() {
        _travelers = const [];
        _selectedTravelerId = null;
        if (!obtainedFix) _position = null;
        _error = _message(error);
      });
      // Fail closed: stop publishing if permission, auth or refresh fails.
      if (session != null) unawaited(_stop());
    }
  }

  Future<void> _stop() async {
    if (_stopping) return;
    final session = _session;
    final pending = _pending;
    ++_generation;
    _session = null;
    _selectedTravelerId = null;
    _travelers = const [];
    _starting = false;
    _stopping = session != null;
    if (_active) setState(() {});
    if (session == null) return;
    try {
      // Wait for an in-flight update so it cannot recreate a revoked session.
      if (pending != null) await pending;
      await widget.repository.stopNearMeLive(session);
    } on Object catch (_) {
      if (_active) setState(() { _error = 'Sharing stopped on this device. The server copy expires within 60 seconds.'; });
    } finally {
      _stopping = false;
      if (_active) setState(() {});
    }
  }

  Future<void> _openProfile(NearMeLiveTraveler person) async {
    await _stop();
    if (!mounted || _disposed) return;
    await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => TravelerProfileScreen(
      travelerId: person.userId, repository: widget.repository, myUserId: widget.myUserId,
    )));
  }

  // Calculate straight-line distance from the two reported fixes, avoiding
  // the server's 0.01 km rounding. This is not a walking/driving ETA.
  double _distanceMeters(NearMeLiveTraveler person) {
    final own = _position;
    if (own == null) return person.distanceKm * 1000;
    return Geolocator.distanceBetween(
      own.latitude, own.longitude, person.latitude, person.longitude,
    );
  }

  String _distance(NearMeLiveTraveler person) {
    final meters = _distanceMeters(person);
    if (meters < 1) return 'Less than 1 m away (est.)';
    if (meters < 1000) return 'About ${meters.round()} m away';
    return 'About ${(meters / 1000).toStringAsFixed(1)} km away';
  }

  bool _lowAccuracy(NearMeLiveTraveler person) {
    final ownAccuracy = _position?.accuracy ?? 0;
    return ownAccuracy > 50 || person.accuracyMeters > 50 ||
        _distanceMeters(person) <= ownAccuracy + person.accuracyMeters;
  }

  String _lastShared(NearMeLiveTraveler person) {
    // The existing API expires each server-received location after 60 seconds.
    final sharedAt = person.expiresAtUtc.subtract(const Duration(seconds: 60));
    final seconds = DateTime.now().toUtc().difference(sharedAt).inSeconds;
    if (seconds < 5) return 'Shared just now';
    return 'Shared about $seconds s ago';
  }

  void _selectTraveler(NearMeLiveTraveler person) {
    if (!_active || !_sharing || !person.isFresh) return;
    setState(() => _selectedTravelerId = person.userId);
  }

  Future<void> _focusTraveler(NearMeLiveTraveler person) async {
    if (!_active || !_sharing || !person.isFresh) return;
    _selectTraveler(person);
    if (_scroll.hasClients) {
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut));
    }
    try {
      await _map?.animateCamera(CameraUpdate.newLatLngZoom(
        LatLng(person.latitude, person.longitude), 15,
      ));
    } catch (_) { /* Map may have been disposed during navigation. */ }
  }

  bool _meetingBusy = false;
  bool _openingMeetings = false;
  bool _pollingMeetings = false;
  int _incomingMeetings = 0;
  Future<void> _pollMeetings() async {
    if (!_active || !_foreground || _pollingMeetings || _openingMeetings) return;
    _pollingMeetings = true;
    try {
      final items = await widget.repository.meetings();
      if (_active && _foreground && !_openingMeetings) setState(() => _incomingMeetings = items.where((m) => m['recipientId'] == widget.myUserId && m['status'] == 'Pending').length);
    } catch (_) { if (_active) setState(() => _incomingMeetings = 0); }
    finally { _pollingMeetings = false; }
  }
  Future<void> _openMeetings({String? focusTravelerId}) async {
    if (_openingMeetings) return;
    _openingMeetings = true;
    try {
      // Stop publishing locally immediately; do not wait for the network revoke
      // before showing the requests page. The revoke still finishes in _stop.
      unawaited(_stop());
      if (!mounted || _disposed || !_foreground) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NearMeMeetingsScreen(repository: widget.repository, myUserId: widget.myUserId, focusTravelerId: focusTravelerId)));
    } finally { _openingMeetings = false; if (_active) unawaited(_pollMeetings()); }
  }

  Future<void> _requestMeeting(NearMeLiveTraveler person) async {
    if (_meetingBusy || !_sharing || !person.isFresh) return;
    _meetingBusy = true;
    try {
      final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const AppText('Send meeting request?'),
        content: Text('Ask ${person.fullName} to share their current location as a meeting point. No place selection is needed. Navigation is available after they accept.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const AppText('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const AppText('Send request'))],
      ));
      if (confirmed != true || !mounted) return;
      if (!_sharing || !_foreground || !_travelers.any((p) => p.userId == person.userId && p.isFresh)) {
        SoloNotice.of(context).show(const NoticeMessage(kind: NoticeKind.warning, content: Text('Location sharing is no longer fresh. Refresh both accounts and try again.')));
        return;
      }
      try {
        await widget.repository.createMeeting(person.userId);
      } catch (error) {
        // A duplicate or a lost response may mean the meeting already exists.
        // Recover only a server-confirmed active meeting with this exact peer.
        var existing = false;
        try {
          final meetings = await widget.repository.meetings();
          existing = meetings.any((m) =>
            ((m['senderId'] == widget.myUserId && m['recipientId'] == person.userId) ||
             (m['recipientId'] == widget.myUserId && m['senderId'] == person.userId)) &&
            (m['status'] == 'Pending' || m['status'] == 'Accepted'));
        } catch (_) { /* Keep the original failure. */ }
        if (!mounted) return;
        if (!existing) {
          SoloNotice.of(context).show(NoticeMessage(kind: NoticeKind.error, content: Text(_message(error))));
          return;
        }
      }
      if (!mounted || !_foreground || ModalRoute.of(context)?.isCurrent != true) return;
      await _openMeetings(focusTravelerId: person.userId);
    } catch (error) {
      if (mounted) SoloNotice.of(context).show(NoticeMessage(kind: NoticeKind.error, content: Text(_message(error))));
    } finally { _meetingBusy = false; }
  }

  Widget _travelerCard(NearMeLiveTraveler person, {bool selected = false}) {
    return _NearMeTravelerCard(
      key: ValueKey((selected ? 'selected-' : 'list-') + person.userId),
      person: person,
      distance: _distance(person),
      lastShared: _lastShared(person),
      lowAccuracy: _lowAccuracy(person),
      onView: () {
        if (_sharing && person.isFresh) unawaited(_openProfile(person));
      },
      onMap: () => unawaited(_focusTraveler(person)),
      onMeet: () => unawaited(_requestMeeting(person)),
      onDismiss: selected ? () => setState(() => _selectedTravelerId = null) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final p = _position;
    final people = _travelers.where((x) => x.isFresh).toList();
    NearMeLiveTraveler? selected;
    for (final person in people) {
      if (person.userId == _selectedTravelerId) {
        selected = person;
        break;
      }
    }
    final markers = <Marker>{
      if (p != null) Marker(markerId: const MarkerId('my-location'),
        position: LatLng(p.latitude, p.longitude),
        icon: _myMarkerIcon,
        zIndexInt: 2,
        infoWindow: InfoWindow(title: 'You', snippet: 'GPS accuracy ±${p.accuracy.round()} m')),
      for (final person in people) Marker(markerId: MarkerId(person.userId),
        position: LatLng(person.latitude, person.longitude),
        icon: _travelerMarkerIcon,
        zIndexInt: 1,
        onTap: () => _selectTraveler(person),
        infoWindow: InfoWindow(title: person.fullName,
          snippet: _distance(person))),
    };
    return Scaffold(
      appBar: AppBar(title: const AppText('Near Me'), actions: [
        IconButton(tooltip: 'Meeting requests', icon: Badge(isLabelVisible: _incomingMeetings > 0, label: Text('$_incomingMeetings'), child: const Icon(Icons.handshake_outlined)), onPressed: () => unawaited(_openMeetings())),
        IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh),
          onPressed: _starting || _stopping ? null : () => unawaited(_refresh(locate: p == null))),
      ]),
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 960), child: ListView(controller: _scroll, padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Icon(Icons.shield_outlined, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(_sharing ? 'Live location sharing is on' : 'Live location sharing is off', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: colors.outlineVariant)),
          child: SwitchListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          title: const AppText('Share my precise live location'),
          subtitle: const Text('Nearby opted-in travelers can see your GPS position, including strangers. Turns on Near Me discovery; stops when you leave or go to the background.'),
          value: _sharing || _starting,
          onChanged: _stopping || (!_sharing && !_starting && _pending != null)
              ? null : (enabled) => unawaited(enabled ? _start() : _stop())),
        ),
        if (_starting || _stopping || _pending != null) const LinearProgressIndicator(),
        if (!_sharing && !_starting && !_stopping && _pending != null)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: AppText('Getting your location. Sharing can be enabled when this check finishes.'),
          ),
        if (_error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 14),
        ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(height: (MediaQuery.sizeOf(context).height * 0.40).clamp(240.0, 380.0).toDouble(),
          child: GoogleMap(
            initialCameraPosition: CameraPosition(target: p == null ? const LatLng(7.87, 80.77) : LatLng(p.latitude, p.longitude), zoom: p == null ? 7 : 14),
            onMapCreated: (controller) { _map = controller; if (_position != null) unawaited(_center()); },
            markers: markers,
            circles: {
              if (p != null && p.accuracy > 0) Circle(
                circleId: const CircleId('my-location-accuracy'),
                center: LatLng(p.latitude, p.longitude),
                radius: p.accuracy,
                strokeWidth: 1,
                strokeColor: Colors.blue.withAlpha(105),
                fillColor: Colors.blue.withAlpha(24),
              ),
            },
            myLocationEnabled: false, myLocationButtonEnabled: false,
            zoomControlsEnabled: true, mapToolbarEnabled: false,
          ))),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: colors.outlineVariant)),
          child: Row(children: [
          const Icon(Icons.location_on, color: Colors.blue), const AppText('You'),
          const SizedBox(width: 12), const Icon(Icons.location_on, color: Colors.green),
          Expanded(child: Text('${people.length} live ${people.length == 1 ? 'traveler' : 'travelers'}')),
          IconButton(tooltip: 'Locate me', icon: const Icon(Icons.my_location),
            onPressed: _starting || _stopping ? null : () => unawaited(_refresh(locate: true))),
        ])),
        const SizedBox(height: 12),
        if (selected != null) _travelerCard(selected, selected: true),
        if (p != null) Text('Your GPS accuracy: ±${p.accuracy.round()} m'),
        if (p != null && p.accuracy > 50) const Padding(
          padding: EdgeInsets.only(top: 4),
          child: AppText('Low location accuracy. Distances and pin positions are approximate.'),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: colors.outlineVariant)),
          child: Row(children: [Icon(Icons.radar, color: colors.primary), const SizedBox(width: 10), const Expanded(child: AppText('Search radius')), DropdownButton<double>(
          value: _radiusKm, items: [1.0, 5.0, 10.0, 25.0].map((km) => DropdownMenuItem(value: km, child: Text('${km.toInt()} km'))).toList(),
          onChanged: _pending != null || _starting || _stopping ? null : (value) {
            if (value == null) return;
            setState(() { _radiusKm = value; _travelers = const []; _selectedTravelerId = null; });
            if (_sharing) unawaited(_refresh());
          })])),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: AppText('Travelers near you', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          if (_sharing) _NearMeInfoChip(icon: Icons.people_outline, label: '${people.length} live'),
        ]),
        const SizedBox(height: 4),
        if (_sharing && people.isNotEmpty)
          Text('Tap a pin to preview a traveler, or view their profile.', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        if (!_sharing) const _NearMeEmptyState(
          icon: Icons.location_off_outlined,
          message: 'Your location is private. Enable live sharing to see other participating travelers.',
        ),
        if (_sharing && people.isEmpty) const _NearMeEmptyState(
          icon: Icons.person_search_outlined,
          message: 'No live-sharing travelers in this radius. Try a wider search area.',
        ),
        for (final person in people) _travelerCard(person),
      ])))),
    );
  }
}


/// Uses the app's existing authenticated traveler-photo widget, with a fallback
/// for travelers who have not uploaded a photo. No extra location data is fetched.
class _NearMeTravelerCard extends StatelessWidget {
  const _NearMeTravelerCard({
    super.key,
    required this.person,
    required this.distance,
    required this.lastShared,
    required this.lowAccuracy,
    required this.onView,
    required this.onMap,
    required this.onMeet,
    this.onDismiss,
  });

  final NearMeLiveTraveler person;
  final String distance;
  final String lastShared;
  final bool lowAccuracy;
  final VoidCallback onView;
  final VoidCallback onMap;
  final VoidCallback onMeet;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final country = person.country?.trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: onDismiss == null ? colors.outlineVariant : colors.primary),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (onDismiss != null) ...[
              Row(children: [
                Expanded(child: AppText('Selected traveler', style: theme.textTheme.labelLarge?.copyWith(color: colors.primary))),
                IconButton(tooltip: 'Close traveler preview', onPressed: onDismiss, icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 4),
            ],
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              ProfilePhotoAvatar(
                travelerId: person.userId,
                radius: 29,
                backgroundColor: colors.secondaryContainer,
                child: Icon(Icons.person_outline, color: colors.onSecondaryContainer, size: 30),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(person.fullName, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Wrap(spacing: 8, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _NearMeInfoChip(icon: Icons.location_on_outlined, label: 'Live sharing', highlighted: true),
                  if (country != null && country.isNotEmpty)
                    _NearMeInfoChip(icon: Icons.public, label: country == 'LK' ? 'Sri Lanka' : country),
                ]),
                if (person.emailVerified) ...[
                  const SizedBox(height: 5),
                  Row(children: [
                    Icon(Icons.verified_outlined, size: 16, color: colors.primary),
                    const SizedBox(width: 5),
                    Expanded(child: AppText('Verified email', style: theme.textTheme.bodySmall)),
                  ]),
                ],
              ])),
            ]),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: colors.surfaceContainerLow, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.near_me_outlined, size: 20, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(distance, style: theme.textTheme.titleSmall?.copyWith(color: colors.primary, fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 12, runSpacing: 6, children: [
                  _NearMeInfoChip(icon: Icons.schedule, label: lastShared),
                  _NearMeInfoChip(icon: Icons.gps_fixed, label: 'GPS ±${person.accuracyMeters.round()} m'),
                ]),
                if (lowAccuracy) ...[
                  const SizedBox(height: 10),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.info_outline, size: 17, color: colors.onSurfaceVariant),
                    const SizedBox(width: 7),
                    Expanded(child: AppText('Distance and pin position may be inaccurate.', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant))),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              if (onDismiss == null) ...[
                OutlinedButton(onPressed: onMap, style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
                  child: const Tooltip(message: 'Locate traveler on map', child: Icon(Icons.map_outlined, semanticLabel: 'Locate traveler on map'))),
                const SizedBox(width: 8),
              ],
              Expanded(child: FilledButton.icon(
                onPressed: onView,
                icon: const Icon(Icons.person_outline, size: 19),
                label: const AppText('View Profile'),
              )),
            ]),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: FilledButton.tonalIcon(
              onPressed: onMeet, icon: const Icon(Icons.navigation_outlined),
              label: const AppText('Meet & Navigate'),
            )),
          ],
        ),
      ),
    );
  }
}

class _NearMeInfoChip extends StatelessWidget {
  const _NearMeInfoChip({required this.icon, required this.label, this.highlighted = false});
  final IconData icon;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = highlighted ? colors.onPrimaryContainer : colors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: highlighted ? colors.primaryContainer : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: foreground),
        const SizedBox(width: 4),
        Flexible(child: Text(label, style: theme.textTheme.labelSmall?.copyWith(color: foreground))),
      ]),
    );
  }
}

class _NearMeEmptyState extends StatelessWidget {
  const _NearMeEmptyState({required this.icon, required this.message});
  final IconData icon;
  final String message;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerLow, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        Icon(icon, size: 30, color: theme.colorScheme.primary),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
      ]),
    );
  }
}
