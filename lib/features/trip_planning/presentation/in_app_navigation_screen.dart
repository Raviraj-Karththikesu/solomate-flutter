import 'dart:async';

import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart'
    as nav;

import '../domain/trip_models.dart';
import 'trip_ui.dart';

import 'package:solomate_flutter/core/location/location_access.dart';

/// Foreground user-initiated driving guidance. The SDK owns the GPS, route,
/// instruction and ETA display. SoloMate does not upload GPS or record a visit.
class InAppNavigationScreen extends StatefulWidget {
  const InAppNavigationScreen({super.key, required this.place});
  final Attraction place;

  @override
  State<InAppNavigationScreen> createState() => _InAppNavigationScreenState();
}

class _InAppNavigationScreenState extends State<InAppNavigationScreen> {
  nav.GoogleNavigationViewController? _controller;
  StreamSubscription<nav.OnArrivalEvent>? _arrival;
  StreamSubscription<nav.RemainingTimeOrDistanceChangedEvent>? _remaining;
  StreamSubscription<nav.RoadSnappedLocationUpdatedEvent>? _location;
  Future<void>? _startup;
  bool _initialized = false;
  bool _ready = false;
  bool _locationSettingsNeeded = false;
  bool _appSettingsNeeded = false;
  bool _busy = true;
  bool _guiding = false;
  bool _arrived = false;
  bool _closing = false;
  bool _allowPop = false;
  String _message = 'Requesting location permission…';
  double? _meters, _seconds;
  Completer<void>? _firstFix;
  bool _routeMetricsActive = false;
  final _noticeToken = Object();
  SoloNotice? _notice;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_notice == null) {
      _notice = SoloNotice.maybeOf(context);
      _notice?.suspendVisualAlerts(_noticeToken);
    }
  }

  @override
  void initState() {
    super.initState();
    _startup = _initialize();
  }

  void _status(String text) {
    if (mounted && !_closing) setState(() => _message = text);
  }

  Future<void> _initialize() async {
    if (mounted && !_closing)
      setState(() {
        _busy = true;
        _ready = false;
        _locationSettingsNeeded = false;
        _appSettingsNeeded = false;
        _message = 'Requesting location permission…';
      });
    try {
      // Asks the standard way and offers Settings when blocked or off.
      await LocationAccessGuide.ensure(
        purpose: 'start navigation',
        interactive: true,
      );
      if (!await Geolocator.isLocationServiceEnabled()) {
        _locationSettingsNeeded = true;
        throw StateError('Turn on Location in Android settings, then retry.');
      }
      var permission = await Geolocator.checkPermission();

      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        _appSettingsNeeded = permission == LocationPermission.deniedForever;
        throw StateError(
          'Allow location access, then retry. If permission is blocked, open app settings.',
        );
      }
      if (_closing) return;
      if (!await nav.GoogleMapsNavigator.areTermsAccepted()) {
        final accepted =
            await nav.GoogleMapsNavigator.showTermsAndConditionsDialog(
              'Google Maps navigation',
              'SoloMate',
            );
        if (!accepted)
          throw StateError('Google navigation terms were not accepted.');
      }
      if (_closing) return;
      await nav.GoogleMapsNavigator.initializeNavigationSession(
        taskRemovedBehavior: nav.TaskRemovedBehavior.quitService,
      );
      _initialized = true;
      if (_closing || !mounted) return;
      _firstFix = Completer<void>();
      _location =
          await nav.GoogleMapsNavigator.setRoadSnappedLocationUpdatedListener((
            event,
          ) {
            final fix = _firstFix;
            if (fix != null &&
                !fix.isCompleted &&
                event.location.latitude.isFinite &&
                event.location.longitude.isFinite)
              fix.complete();
          });
      _arrival = nav.GoogleMapsNavigator.setOnArrivalListener((event) {
        if (!mounted || _closing || !_guiding || _arrived) return;
        setState(() {
          _arrived = true;
          _guiding = false;
          _routeMetricsActive = false;
          _meters = null;
          _seconds = null;
          _message = 'Arrived at ${widget.place.name}';
        });
        unawaited(
          nav.GoogleMapsNavigator.stopGuidance().catchError((Object _) {}),
        );
      });
      _remaining =
          nav.GoogleMapsNavigator.setOnRemainingTimeOrDistanceChangedListener(
            (event) {
              if (!mounted || _closing || _arrived || !_routeMetricsActive)
                return;
              setState(() {
                _meters =
                    event.remainingDistance.isFinite &&
                        event.remainingDistance >= 0
                    ? event.remainingDistance
                    : null;
                _seconds =
                    event.remainingTime.isFinite && event.remainingTime >= 0
                    ? event.remainingTime
                    : null;
              });
            },
            remainingTimeThresholdSeconds: 5,
            remainingDistanceThresholdMeters: 10,
          );
      if (mounted && !_closing)
        setState(() {
          _ready = true;
          _message = 'Acquiring GPS location…';
        });
    } catch (e) {
      await _shutdown();
      _status(_friendlyError(e, setup: true));
      if (mounted && !_closing) setState(() => _busy = false);
    }
  }

  void _onViewCreated(nav.GoogleNavigationViewController controller) {
    if (_closing || !_ready || _controller != null) return;
    _controller = controller;
    // Serialize initialization and route setup, so closing can await either.
    _startup = _startRoute();
  }

  Future<void> _startRoute() async {
    if (_closing || _controller == null || !_initialized) return;
    if (mounted)
      setState(() {
        _busy = true;
        _routeMetricsActive = false;
        _meters = null;
        _seconds = null;
        _message = 'Acquiring GPS location…';
      });
    try {
      await _controller!.setMyLocationEnabled(true);
      await _firstFix!.future.timeout(const Duration(seconds: 45));
      if (_closing) return;
      final p = widget.place;
      final id = p.googlePlaceId;
      final waypoint = id != null && id.isNotEmpty
          ? nav.NavigationWaypoint.withPlaceID(title: p.name, placeID: id)
          : nav.NavigationWaypoint.withLatLngTarget(
              title: p.name,
              target: nav.LatLng(
                latitude: p.latitude!,
                longitude: p.longitude!,
              ),
            );
      _status('Calculating driving route…');
      _routeMetricsActive = true;
      final result = await nav.GoogleMapsNavigator.setDestinations(
        nav.Destinations(
          waypoints: [waypoint],
          displayOptions: nav.NavigationDisplayOptions(
            showDestinationMarkers: true,
          ),
          routingOptions: nav.RoutingOptions(
            travelMode: nav.NavigationTravelMode.driving,
          ),
        ),
      );
      if (result != nav.NavigationRouteStatus.statusOk) {
        throw StateError(
          'Google could not calculate a route (${result.name}).',
        );
      }
      if (_closing) return;
      await _controller!.setNavigationUIEnabled(true);
      if (_closing) return;
      await nav.GoogleMapsNavigator.setAudioGuidance(
        nav.NavigationAudioGuidanceSettings(
          guidanceType: nav.NavigationAudioGuidanceType.alertsAndGuidance,
        ),
      );
      if (_closing) return;
      _guiding = true;
      await nav.GoogleMapsNavigator.startGuidance();
      if (!_arrived) _status('Driving guidance active');
    } catch (e) {
      _guiding = false;
      _routeMetricsActive = false;
      _meters = null;
      _seconds = null;
      try {
        await nav.GoogleMapsNavigator.stopGuidance();
      } catch (_) {}
      _status(_friendlyError(e, setup: false));
    } finally {
      if (mounted && !_closing) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object error, {required bool setup}) {
    if (error is StateError) return error.message.toString();
    if (error is TimeoutException)
      return 'GPS fix unavailable. Move to an open area, check precise location, and retry.';
    final diagnostic = error.toString();
    if (diagnostic.contains('notAuthorized'))
      return 'Google navigation is not authorized. Check the Android Maps API key, SDK permissions and billing.';
    debugPrint('SoloMate navigation failure: ${error.runtimeType}');
    return setup
        ? 'Navigation setup failed. Check internet and location, then retry.'
        : 'Could not start guidance. Check internet and GPS, then retry or return to the trip.';
  }

  Future<void> _shutdown() async {
    _ready = false;
    _routeMetricsActive = false;
    _meters = null;
    _seconds = null;
    try {
      await _arrival?.cancel();
    } catch (_) {}
    try {
      await _remaining?.cancel();
    } catch (_) {}
    try {
      await _location?.cancel();
    } catch (_) {}
    _arrival = null;
    _remaining = null;
    _location = null;
    _controller = null;
    if (_initialized) {
      try {
        await nav.GoogleMapsNavigator.stopGuidance();
      } catch (_) {}
      try {
        await nav.GoogleMapsNavigator.cleanup();
      } catch (_) {}
      _initialized = false;
    }
  }

  Future<void> _close(bool arrived) async {
    if (_closing) return;
    setState(() {
      _closing = true;
      _message = 'Stopping navigation…';
    });
    final fix = _firstFix;
    if (fix != null && !fix.isCompleted) fix.complete();
    try {
      await _startup;
    } catch (_) {}
    await _shutdown();
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(arrived);
    });
  }

  @override
  void dispose() {
    _notice?.resumeVisualAlerts(_noticeToken);
    _closing = true;
    final fix = _firstFix;
    if (fix != null && !fix.isCompleted) fix.complete();
    // Covers unexpected parent disposal as well as the normal close action.
    if (!_allowPop)
      unawaited(() async {
        try {
          await _startup;
        } catch (_) {}
        await _shutdown();
      }());
    super.dispose();
  }

  String get _distance {
    final meters = _meters;
    if (!_guiding || _closing || _busy || meters == null) return '—';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String get _driveTime {
    final seconds = _seconds;
    if (!_guiding || _closing || _busy || seconds == null) return '—';
    if (seconds > 0 && seconds < 60) return '<1 min';
    final minutes = (seconds / 60).round();
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '$minutes min';
    return rest == 0 ? '$hours h' : '$hours h $rest min';
  }

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop: _allowPop,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) unawaited(_close(_arrived));
    },
    child: Theme(
      data: tripPlanningTheme(context),
      child: Scaffold(
        appBar: AppBar(
          title: const AppText(
            'SoloMate | Live Navigation',
            style: TextStyle(fontSize: 18),
          ),
          leading: IconButton(
            onPressed: _closing ? null : () => _close(_arrived),
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.navigation, color: tripGreen),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.place.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(_message),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_busy && !_closing) const LinearProgressIndicator(),
              Expanded(
                child: _ready && _initialized && _location != null
                    ? nav.GoogleMapsNavigationView(
                        onViewCreated: _onViewCreated,
                        initialNavigationUIEnabledPreference:
                            nav.NavigationUIEnabledPreference.disabled,
                      )
                    : Center(
                        child: Icon(
                          Icons.map_outlined,
                          size: 72,
                          color: tripGreen,
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Expanded(
                          child: Text(
                            'Remaining: $_distance',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Drive time: $_driveTime',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_arrived)
                      const Text(
                        'Visit this attraction before continuing. You can confirm the visit on the trip screen.',
                      ),
                    if (!_busy && !_ready && !_closing) ...[
                      if (_locationSettingsNeeded)
                        TextButton(
                          onPressed: () {
                            Geolocator.openLocationSettings();
                          },
                          child: const AppText('Open location settings'),
                        ),
                      if (_appSettingsNeeded)
                        TextButton(
                          onPressed: () {
                            Geolocator.openAppSettings();
                          },
                          child: const AppText('Open app settings'),
                        ),
                      OutlinedButton(
                        onPressed: () {
                          _startup = _initialize();
                        },
                        child: const Text('Retry setup'),
                      ),
                    ],
                    if (!_busy &&
                        !_guiding &&
                        !_arrived &&
                        !_closing &&
                        _controller != null)
                      OutlinedButton(
                        onPressed: () {
                          _startup = _startRoute();
                        },
                        child: const Text('Retry route'),
                      ),
                    const SizedBox(height: 8),
                    TripActionButton(
                      label: _arrived
                          ? 'Return to trip / confirm visit'
                          : 'Stop navigation',
                      onPressed: _closing ? null : () => _close(_arrived),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
