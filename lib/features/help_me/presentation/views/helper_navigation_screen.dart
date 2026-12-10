import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart'
    as nav;
import 'package:latlong2/latlong.dart' as ll;
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/errors/api_failure.dart';
import '../../domain/help_models.dart';
import '../../infrastructure/help_me_api_repository.dart';
import '../widgets/help_tracking.dart';

/// Google Maps directions to [destination] in the browser or the Maps app.
Uri googleMapsDirections(HelpDestination destination) => Uri.https(
  'www.google.com',
  '/maps/dir/',
  {
    'api': '1',
    'destination': '${destination.latitude},${destination.longitude}',
    'travelmode': 'driving',
  },
);

/// What the helper's navigation screen shows when it cannot navigate.
String explainDestinationFailure(Object error) {
  if (error is ApiFailure) {
    if (error.statusCode == 409) {
      return 'Navigation has ended: this help request is no longer on the way.';
    }
    if (error.statusCode == 404) {
      return 'The traveler has not shared an exact location, so there is '
          'nowhere to navigate to. Use the location label and HelpMe chat.';
    }
  }

  return 'The destination could not be loaded. Check your connection and try again.';
}

/// Helper side: in-app turn-by-turn directions to the traveler (Google
/// Navigation SDK on Android). While it runs it sends the helper's position,
/// distance and time left, and the route to the traveler. It stops by itself
/// when the helper arrives or the request is cancelled. Where the SDK is not
/// available (web, iOS without setup) it offers Google Maps directions.
class HelperNavigationScreen extends StatefulWidget {
  const HelperNavigationScreen({
    super.key,
    required this.repository,
    required this.assignment,
    this.useNavigationSdk,
  });

  final HelpMeApiRepository repository;
  final HelpAssignment assignment;

  /// Overrides the platform check (tests).
  final bool? useNavigationSdk;

  @override
  State<HelperNavigationScreen> createState() => _HelperNavigationScreenState();
}

class _HelperNavigationScreenState extends State<HelperNavigationScreen> {
  HelpDestination? _destination;
  String? _problem;
  String _status = 'Loading the traveler\'s location...';
  bool _sessionReady = false;
  bool _guiding = false;
  bool _arrived = false;
  bool _ended = false;
  bool _busy = false;

  late HelpAssignment _assignment = widget.assignment;
  Timer? _watch;
  Timer? _publish;
  StreamSubscription<nav.RoadSnappedLocationUpdatedEvent>? _locations;
  StreamSubscription<nav.RemainingTimeOrDistanceChangedEvent>? _remaining;
  StreamSubscription<nav.OnArrivalEvent>? _arrival;
  StreamSubscription<void>? _routeChanged;

  nav.LatLng? _position;
  int? _remainingMeters;
  int? _remainingSeconds;
  String? _routePolyline;
  bool _routeSent = false;
  final Completer<void> _firstFix = Completer<void>();

  bool get _sdk =>
      widget.useNavigationSdk ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  @override
  void initState() {
    super.initState();
    _start();
    // Follow the assignment: a cancellation or completion ends navigation.
    _watch = Timer.periodic(const Duration(seconds: 5), (_) => _checkStatus());
  }

  @override
  void dispose() {
    _stopAll();
    super.dispose();
  }

  void _say(String text) {
    if (mounted) setState(() => _status = text);
  }

  Future<void> _start() async {
    try {
      final destination = await widget.repository.destination(
        _assignment.assignmentId,
      );
      if (!mounted) return;
      setState(() => _destination = destination);
    } on Object catch (error) {
      if (mounted) setState(() => _problem = explainDestinationFailure(error));
      return;
    }

    if (!_sdk) {
      _say('Turn-by-turn directions inside SoloMate need the Android app.');
      return;
    }

    await _startNavigation();
  }

  Future<void> _startNavigation() async {
    try {
      if (!await nav.GoogleMapsNavigator.areTermsAccepted()) {
        final accepted = await nav
            .GoogleMapsNavigator.showTermsAndConditionsDialog(
          'SoloMate navigation',
          'SoloMate',
        );
        if (!accepted) {
          _say('Navigation needs the Google terms to be accepted.');
          return;
        }
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _say('Location permission is off, so navigation cannot start.');
        return;
      }

      await nav.GoogleMapsNavigator.initializeNavigationSession();
      if (!mounted) return;
      helperNavigationActive.value = true;
      setState(() => _sessionReady = true);
      _say('Finding your location...');

      _locations = await nav.GoogleMapsNavigator
          .setRoadSnappedLocationUpdatedListener((event) {
        _position = event.location;
        if (!_firstFix.isCompleted) _firstFix.complete();
      });
      _remaining = nav.GoogleMapsNavigator
          .setOnRemainingTimeOrDistanceChangedListener(
        (event) {
          _remainingMeters = event.remainingDistance.round();
          _remainingSeconds = event.remainingTime.round();
        },
        remainingTimeThresholdSeconds: 5,
        remainingDistanceThresholdMeters: 20,
      );
      _arrival = nav.GoogleMapsNavigator.setOnArrivalListener((_) => _onArrival());
      _routeChanged = nav.GoogleMapsNavigator.setOnRouteChangedListener(
        _captureRoute,
      );

      // Route calculation needs a location fix first.
      await _firstFix.future.timeout(const Duration(seconds: 30));
      final destination = _destination!;
      final status = await nav.GoogleMapsNavigator.setDestinations(
        nav.Destinations(
          waypoints: [
            nav.NavigationWaypoint.withLatLngTarget(
              title: destination.label ?? 'Traveler',
              target: nav.LatLng(
                latitude: destination.latitude,
                longitude: destination.longitude,
              ),
            ),
          ],
          displayOptions: nav.NavigationDisplayOptions(
            showDestinationMarkers: true,
          ),
          routingOptions: nav.RoutingOptions(
            travelMode: nav.NavigationTravelMode.driving,
          ),
        ),
      );
      if (status != nav.NavigationRouteStatus.statusOk) {
        _say(_routeProblem(status));
        return;
      }

      await nav.GoogleMapsNavigator.startGuidance();
      await _captureRoute();
      if (!mounted) return;
      setState(() => _guiding = true);
      _say('Navigating to the traveler.');
      _publish = Timer.periodic(const Duration(seconds: 3), (_) => _send());
      _send();
    } on TimeoutException {
      _say('Your location is not available yet. Move to an open area and try again.');
    } on Object {
      _say('Navigation could not start on this device.');
    }
  }

  String _routeProblem(nav.NavigationRouteStatus status) => switch (status) {
    nav.NavigationRouteStatus.apiKeyNotAuthorized =>
      'This app\'s Google key is not allowed to use navigation. '
          'The Navigation SDK must be enabled for it.',
    nav.NavigationRouteStatus.routeNotFound =>
      'No route to the traveler was found.',
    nav.NavigationRouteStatus.networkError =>
      'No connection, so the route could not be calculated.',
    nav.NavigationRouteStatus.quotaExceeded =>
      'Navigation is busy right now. Try again shortly.',
    nav.NavigationRouteStatus.locationUnavailable =>
      'Your location is not available yet.',
    _ => 'The route could not be calculated ($status).',
  };

  /// Keeps the current route as an encoded polyline for the traveler's map.
  Future<void> _captureRoute() async {
    try {
      final segments = await nav.GoogleMapsNavigator.getRouteSegments();
      final points = <ll.LatLng>[
        for (final segment in segments)
          for (final point in segment.latLngs ?? const <nav.LatLng?>[])
            if (point != null) ll.LatLng(point.latitude, point.longitude),
      ];
      if (points.length > 1) {
        _routePolyline = encodePolyline(points);
        _routeSent = false;
      }
    } on Object {
      // The traveler still sees the position, distance and time.
    }
  }

  Future<void> _send() async {
    final position = _position;
    if (position == null || _ended) return;

    final route = _routeSent ? null : _routePolyline;
    try {
      await widget.repository.publishTracking(
        assignmentId: _assignment.assignmentId,
        latitude: position.latitude,
        longitude: position.longitude,
        remainingMeters: _remainingMeters,
        remainingSeconds: _remainingSeconds,
        routePolyline: route,
      );
      if (route != null) _routeSent = true;
    } on ApiFailure catch (error) {
      // 409: the assignment is no longer on the way.
      if (error.statusCode == 409) await _end('Navigation has ended.');
    } on Object {
      // A missed update is replaced by the next one.
    }
  }

  Future<void> _onArrival() async {
    if (_arrived) return;
    _arrived = true;
    await _stopGuidance();
    if (mounted) setState(() {});
    _say('You have arrived. Confirm it so the traveler knows.');
  }

  Future<void> _confirmArrival() async {
    setState(() => _busy = true);
    try {
      await widget.repository.markProgress(_assignment, 'ARRIVED');
      await _end('Arrival confirmed.');
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (mounted) setState(() => _busy = false);
      _say('Arrival could not be confirmed. Try again.');
    }
  }

  Future<void> _checkStatus() async {
    try {
      final latest = await widget.repository.assignment(
        _assignment.assignmentId,
      );
      _assignment = latest;
      // 1 Assigned, 2 On the way. Anything else ends navigation.
      if (latest.status != 1 && latest.status != 2) {
        await _end(
          latest.status == 5
              ? 'The traveler cancelled this request. Navigation has stopped.'
              : 'This request has moved on. Navigation has stopped.',
        );
      }
    } on Object {
      // Try again on the next tick.
    }
  }

  Future<void> _stopGuidance() async {
    _publish?.cancel();
    if (!_guiding) return;
    _guiding = false;
    try {
      await nav.GoogleMapsNavigator.stopGuidance();
      await nav.GoogleMapsNavigator.clearDestinations();
    } on Object {
      // The session is cleaned up when the screen closes.
    }
  }

  Future<void> _end(String message) async {
    if (_ended) return;
    _ended = true;
    await _stopGuidance();
    _say(message);
  }

  void _stopAll() {
    _watch?.cancel();
    _publish?.cancel();
    _locations?.cancel();
    _remaining?.cancel();
    _arrival?.cancel();
    _routeChanged?.cancel();
    helperNavigationActive.value = false;
    if (_sessionReady) {
      unawaited(
        nav.GoogleMapsNavigator.cleanup().catchError((Object _) {}),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final destination = _destination;

    return Scaffold(
      appBar: AppBar(title: const AppText('Navigate to traveler')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('helper_nav_status'),
            padding: const EdgeInsets.all(12),
            color: const Color(0xFFE8F3E7),
            child: Text(_problem ?? _status),
          ),
          if (_sessionReady && !_ended && !_arrived)
            Expanded(
              child: nav.GoogleMapsNavigationView(
                onViewCreated: (controller) {
                  controller.setMyLocationEnabled(true);
                },
                initialNavigationUIEnabledPreference:
                    nav.NavigationUIEnabledPreference.automatic,
              ),
            )
          else
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (destination != null && !_ended) ...[
                        const Icon(
                          Icons.location_on,
                          size: 48,
                          color: Color(0xFF075C2C),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          destination.label ?? 'Traveler',
                          key: const Key('helper_nav_destination'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_arrived && !_ended)
                        FilledButton.icon(
                          key: const Key('helper_nav_confirm_arrival'),
                          onPressed: _busy ? null : _confirmArrival,
                          icon: const Icon(Icons.check),
                          label: const AppText('I have arrived'),
                        ),
                      if (destination != null && !_sdk && !_ended)
                        FilledButton.icon(
                          key: const Key('helper_nav_open_maps'),
                          onPressed: () => launchUrl(
                            googleMapsDirections(destination),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.navigation),
                          label: const Text('Open directions in Google Maps'),
                        ),
                      if (_ended || _problem != null)
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const AppText('Back to HelpMe'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
