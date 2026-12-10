import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart'
    as nav;

import '../domain/trip_models.dart';
import 'trip_ui.dart';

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
  bool _busy = true;
  bool _guiding = false;
  bool _arrived = false;
  bool _closing = false;
  bool _allowPop = false;
  String _message = 'Requesting location permission…';
  double? _meters, _seconds;
  Completer<void>? _firstFix;

  @override
  void initState() {
    super.initState();
    _startup = _initialize();
  }

  void _status(String text) {
    if (mounted && !_closing) setState(() => _message = text);
  }

  Future<void> _initialize() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError(
          'Turn on Location in Android settings and reopen navigation.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        throw StateError(
          'Allow precise location in app settings, then reopen navigation.',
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
          _message = 'Arrived at ${widget.place.name}';
        });
        unawaited(
          nav.GoogleMapsNavigator.stopGuidance().catchError((Object _) {}),
        );
      });
      _remaining =
          nav.GoogleMapsNavigator.setOnRemainingTimeOrDistanceChangedListener(
            (event) {
              if (!mounted || _closing || _arrived) return;
              setState(() {
                _meters = event.remainingDistance;
                _seconds = event.remainingTime;
              });
            },
            remainingTimeThresholdSeconds: 5,
            remainingDistanceThresholdMeters: 10,
          );
      if (mounted && !_closing)
        setState(() => _message = 'Acquiring GPS location…');
    } catch (e) {
      _status('Navigation setup failed: $e');
      if (mounted && !_closing) setState(() => _busy = false);
    }
  }

  void _onViewCreated(nav.GoogleNavigationViewController controller) {
    _controller = controller;
    // Serialize initialization and route setup, so closing can await either.
    _startup = _startRoute();
  }

  Future<void> _startRoute() async {
    if (_closing || _controller == null || !_initialized) return;
    if (mounted)
      setState(() {
        _busy = true;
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
      _status('Navigation could not start: $e');
    } finally {
      if (mounted && !_closing) setState(() => _busy = false);
    }
  }

  Future<void> _shutdown() async {
    await _arrival?.cancel();
    await _remaining?.cancel();
    await _location?.cancel();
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

  String get _distance => _meters == null || !_meters!.isFinite || _meters! < 0
      ? '—'
      : '${(_meters! / 1000).toStringAsFixed(1)} km';
  String get _eta => _seconds == null || !_seconds!.isFinite || _seconds! < 0
      ? '—'
      : '${(_seconds! / 60).ceil()} min';

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop: _allowPop,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) unawaited(_close(_arrived));
    },
    child: Theme(
      data: tripPlanningTheme(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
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
                    const Icon(Icons.navigation, color: tripGreen),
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
                child: _initialized && _location != null
                    ? nav.GoogleMapsNavigationView(
                        onViewCreated: _onViewCreated,
                        initialNavigationUIEnabledPreference:
                            nav.NavigationUIEnabledPreference.disabled,
                      )
                    : const Center(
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
                        Text('Remaining: $_distance'),
                        Text('Live ETA: $_eta'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_arrived)
                      const Text(
                        'Visit this attraction before continuing. Arrival does not automatically complete your trip.',
                      ),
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
                          ? 'Return to trip / next stop'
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
