import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as g;
import 'package:latlong2/latlong.dart';

import '../../../core/config/maps_config.dart';
import 'route_map_preview.dart' show decodePolyline;
import 'trip_ui.dart';

/// One numbered place on the trip map.
final class MapStop {
  const MapStop({
    required this.label,
    required this.latitude,
    required this.longitude,
    this.day = 1,
    this.markerText,
  });

  final String label;
  final double latitude;
  final double longitude;
  final int day;
  final String? markerText;

  LatLng get point => LatLng(latitude, longitude);
}

/// A Local Lens service shown on the map next to the trip stops.
final class MapServicePin {
  const MapServicePin({
    required this.id,
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final String label;
  final double latitude;
  final double longitude;

  LatLng get point => LatLng(latitude, longitude);
}

const serviceColor = Color(0xFFE9A200);

/// Moves the camera of whichever map is showing (Google or the fallback).
final class TripMapController {
  void Function(double latitude, double longitude, double zoom)? _move;

  void move(double latitude, double longitude, [double zoom = 14]) =>
      _move?.call(latitude, longitude, zoom);
}

const _dayColors = [
  Color(0xFF159447),
  Color(0xFFE76F51),
  Color(0xFF2A6FDB),
  Color(0xFF8E44AD),
  Color(0xFFE9A200),
];

Color dayColor(int day) => _dayColors[(day - 1).abs() % _dayColors.length];

/// A real interactive map. Markers show the chosen stop order. Only a valid
/// road polyline returned by the server is rendered as a route.
final class TripMap extends StatelessWidget {
  const TripMap({
    super.key,
    required this.stops,
    this.encodedPolyline,
    this.height = 220,
    this.interactive = true,
    this.onStopTap,
    this.controller,
    this.mapPadding = EdgeInsets.zero,
    this.terrain = false,
    this.services = const [],
    this.onServiceTap,
  });

  /// Space the Google map keeps clear (for example under a bottom sheet).
  final EdgeInsets mapPadding;
  final bool terrain;
  final List<MapStop> stops;
  final String? encodedPolyline;
  final double height;
  final bool interactive;
  final ValueChanged<MapStop>? onStopTap;
  final TripMapController? controller;

  /// Local Lens services near the trip; they never change the camera fit.
  final List<MapServicePin> services;
  final ValueChanged<MapServicePin>? onServiceTap;

  @override
  Widget build(BuildContext context) {
    if (stops.isEmpty) return const SizedBox.shrink();

    return MapsConfig.hasGoogleKey
        ? _GoogleTripMap(
            stops: stops,
            encodedPolyline: encodedPolyline,
            height: height,
            interactive: interactive,
            onStopTap: onStopTap,
            controller: controller,
            padding: mapPadding,
            terrain: terrain,
            services: services,
            onServiceTap: onServiceTap,
          )
        : _OsmTripMap(
            stops: stops,
            encodedPolyline: encodedPolyline,
            height: height,
            interactive: interactive,
            onStopTap: onStopTap,
            controller: controller,
            services: services,
            onServiceTap: onServiceTap,
          );
  }

  /// The route line the server returned, or null when none exists.
  static List<LatLng>? routeOf(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;

    try {
      final points = decodePolyline(encoded);
      if (points.length >= 2) {
        return [for (final (lat, lng) in points) LatLng(lat, lng)];
      }
    } on FormatException {
      return null;
    }

    return null;
  }
}

/// The labelled OpenStreetMap fallback used when no Google Maps key is set.
final class _OsmTripMap extends StatefulWidget {
  const _OsmTripMap({
    required this.stops,
    required this.encodedPolyline,
    required this.height,
    required this.interactive,
    required this.onStopTap,
    required this.controller,
    required this.services,
    required this.onServiceTap,
  });

  final List<MapStop> stops;
  final String? encodedPolyline;
  final double height;
  final bool interactive;
  final ValueChanged<MapStop>? onStopTap;
  final TripMapController? controller;
  final List<MapServicePin> services;
  final ValueChanged<MapServicePin>? onServiceTap;

  @override
  State<_OsmTripMap> createState() => _OsmTripMapState();
}

final class _OsmTripMapState extends State<_OsmTripMap> {
  final MapController _map = MapController();

  @override
  void initState() {
    super.initState();
    widget.controller?._move = (lat, lng, zoom) =>
        _map.move(LatLng(lat, lng), zoom);
  }

  @override
  void dispose() {
    widget.controller?._move = null;
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stops = widget.stops;
    final encodedPolyline = widget.encodedPolyline;
    final height = widget.height;
    final interactive = widget.interactive;
    final onStopTap = widget.onStopTap;
    final controller = _map;

    final route = TripMap.routeOf(encodedPolyline);
    final hasDrivingRoute = route != null;
    final points = [for (final stop in stops) stop.point];
    final line = route ?? points;
    final single = points.length == 1;

    return Semantics(
      label: 'Map of your trip with ${stops.length} places',
      child: SizedBox(
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: FlutterMap(
            mapController: controller,
            options: MapOptions(
              initialCenter: points.first,
              initialZoom: single ? 13 : 9,
              initialCameraFit: single
                  ? null
                  : CameraFit.coordinates(
                      coordinates: points,
                      padding: const EdgeInsets.all(40),
                      maxZoom: 14,
                    ),
              interactionOptions: InteractionOptions(
                flags: interactive
                    ? InteractiveFlag.all & ~InteractiveFlag.rotate
                    : InteractiveFlag.none,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'lk.solomate.traveler',
              ),
              if (line.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: line,
                      strokeWidth: 4,
                      color: hasDrivingRoute
                          ? const Color(0xFF1769EA)
                          : const Color(0xFF62766D),
                      pattern: hasDrivingRoute
                          ? const StrokePattern.solid()
                          : StrokePattern.dashed(segments: const [10, 8]),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  for (final service in widget.services)
                    Marker(
                      point: service.point,
                      width: 30,
                      height: 30,
                      child: GestureDetector(
                        key: Key('map_service_${service.id}'),
                        onTap: widget.onServiceTap == null
                            ? null
                            : () => widget.onServiceTap!(service),
                        child: Tooltip(
                          message: service.label,
                          child: Container(
                            decoration: BoxDecoration(
                              color: serviceColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [
                                BoxShadow(blurRadius: 4, color: Colors.black38),
                              ],
                            ),
                            child: const Icon(
                              Icons.storefront,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  for (var i = 0; i < stops.length; i++)
                    Marker(
                      point: stops[i].point,
                      width: 34,
                      height: 34,
                      child: GestureDetector(
                        key: Key('map_stop_$i'),
                        onTap: onStopTap == null
                            ? null
                            : () => onStopTap(stops[i]),
                        child: Tooltip(
                          message: stops[i].label,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: dayColor(stops[i].day),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [
                                BoxShadow(blurRadius: 4, color: Colors.black38),
                              ],
                            ),
                            child: Text(
                              stops[i].markerText ?? '${i + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              RichAttributionWidget(
                alignment: AttributionAlignment.bottomLeft,
                attributions: [
                  TextSourceAttribution(
                    '© OpenStreetMap contributors (Google Maps key not configured)',
                  ),
                  if (!hasDrivingRoute && stops.length > 1)
                    TextSourceAttribution(
                      'Straight-line outline, not a driving route',
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Google Maps view, used when GOOGLE_MAPS_API_KEY is configured.
final class _GoogleTripMap extends StatefulWidget {
  const _GoogleTripMap({
    required this.stops,
    required this.encodedPolyline,
    required this.height,
    required this.interactive,
    required this.onStopTap,
    required this.controller,
    required this.padding,
    required this.terrain,
    required this.services,
    required this.onServiceTap,
  });

  final List<MapStop> stops;
  final String? encodedPolyline;
  final double height;
  final bool interactive;
  final ValueChanged<MapStop>? onStopTap;
  final TripMapController? controller;
  final EdgeInsets padding;
  final bool terrain;
  final List<MapServicePin> services;
  final ValueChanged<MapServicePin>? onServiceTap;

  @override
  State<_GoogleTripMap> createState() => _GoogleTripMapState();
}

final class _GoogleTripMapState extends State<_GoogleTripMap> {
  g.GoogleMapController? _map;
  final Map<String, g.BitmapDescriptor> _icons = {};
  final Set<String> _pendingIcons = {};

  String _iconKey(MapStop stop, int index) =>
      '${widget.terrain}:${stop.day}:${stop.markerText ?? (index + 1)}';

  Color _markerColor(MapStop stop) => !widget.terrain
      ? dayColor(stop.day)
      : (int.tryParse(stop.markerText ?? '') != null
            ? const Color(0xFFEA3838)
            : const Color(0xFF159447));

  @override
  void initState() {
    super.initState();
    _loadIcons();
  }

  @override
  void didUpdateWidget(covariant _GoogleTripMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadIcons();
    final before = oldWidget.stops.map((s) => s.point).toList();
    final after = widget.stops.map((s) => s.point).toList();
    final changed =
        before.length != after.length ||
        List.generate(
          before.length < after.length ? before.length : after.length,
          (i) => before[i] != after[i],
        ).any((v) => v);
    if (changed || oldWidget.encodedPolyline != widget.encodedPolyline) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fit();
      });
    }
  }

  Future<void> _loadIcons() async {
    for (var i = 0; i < widget.stops.length; i++) {
      final stop = widget.stops[i];
      final key = _iconKey(stop, i);
      if (_icons.containsKey(key) || !_pendingIcons.add(key)) continue;
      try {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        final color = _markerColor(stop);
        canvas.drawCircle(
          const Offset(36, 36),
          34,
          Paint()..color = Colors.white,
        );
        canvas.drawCircle(const Offset(36, 36), 30, Paint()..color = color);
        final painter = TextPainter(
          text: TextSpan(
            text: stop.markerText ?? '${i + 1}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(
          canvas,
          Offset((72 - painter.width) / 2, (72 - painter.height) / 2),
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(72, 72);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        picture.dispose();
        painter.dispose();
        if (!mounted) return;
        if (bytes != null) {
          setState(
            () => _icons[key] = g.BitmapDescriptor.bytes(
              bytes.buffer.asUint8List(),
              width: 36,
              height: 36,
            ),
          );
        }
      } catch (_) {
        // The standard pin still identifies the place if image creation fails.
      } finally {
        _pendingIcons.remove(key);
      }
    }
  }

  /// Bounds of the whole route when there is one, otherwise of the stops.
  g.LatLngBounds _bounds() {
    final route = TripMap.routeOf(widget.encodedPolyline);
    final points = [for (final stop in widget.stops) stop.point, ...?route];
    var south = points.first.latitude;
    var north = south;
    var west = points.first.longitude;
    var east = west;

    for (final point in points) {
      if (point.latitude < south) south = point.latitude;
      if (point.latitude > north) north = point.latitude;
      if (point.longitude < west) west = point.longitude;
      if (point.longitude > east) east = point.longitude;
    }

    return g.LatLngBounds(
      southwest: g.LatLng(south, west),
      northeast: g.LatLng(north, east),
    );
  }

  Future<void> _fit() async {
    final map = _map;
    if (map == null || widget.stops.length < 2) return;

    try {
      await map.animateCamera(g.CameraUpdate.newLatLngBounds(_bounds(), 48));
    } on Object {
      // The camera may not be laid out yet; the initial position still shows
      // the first stop.
    }
  }

  @override
  void dispose() {
    widget.controller?._move = null;
    _map?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stops = widget.stops;
    final route = TripMap.routeOf(widget.encodedPolyline);
    final points = route ?? <LatLng>[];

    return Semantics(
      label: 'Google map of your trip with ${stops.length} places',
      child: SizedBox(
        height: widget.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: g.GoogleMap(
            mapType: widget.terrain ? g.MapType.terrain : g.MapType.normal,
            initialCameraPosition: g.CameraPosition(
              target: g.LatLng(stops.first.latitude, stops.first.longitude),
              zoom: stops.length == 1 ? 13 : 9,
            ),
            onMapCreated: (controller) {
              _map = controller;
              widget.controller?._move = (lat, lng, zoom) =>
                  controller.animateCamera(
                    g.CameraUpdate.newLatLngZoom(g.LatLng(lat, lng), zoom),
                  );
              _fit();
            },
            markers: {
              for (var i = 0; i < stops.length; i++)
                g.Marker(
                  markerId: g.MarkerId('stop_$i'),
                  position: g.LatLng(stops[i].latitude, stops[i].longitude),
                  infoWindow: g.InfoWindow(
                    title:
                        '${stops[i].markerText ?? (i + 1)}. ${stops[i].label}',
                    snippet: 'Day ${stops[i].day}',
                  ),
                  anchor: _icons.containsKey(_iconKey(stops[i], i))
                      ? const Offset(0.5, 0.5)
                      : const Offset(0.5, 1),
                  icon:
                      _icons[_iconKey(stops[i], i)] ??
                      g.BitmapDescriptor.defaultMarkerWithHue(
                        HSVColor.fromColor(_markerColor(stops[i])).hue,
                      ),
                  onTap: widget.onStopTap == null
                      ? null
                      : () => widget.onStopTap!(stops[i]),
                ),
              for (final service in widget.services)
                g.Marker(
                  markerId: g.MarkerId('service_${service.id}'),
                  position: g.LatLng(service.latitude, service.longitude),
                  infoWindow: g.InfoWindow(
                    title: service.label,
                    snippet: 'Local Lens service',
                    onTap: widget.onServiceTap == null
                        ? null
                        : () => widget.onServiceTap!(service),
                  ),
                  icon: g.BitmapDescriptor.defaultMarkerWithHue(
                    g.BitmapDescriptor.hueOrange,
                  ),
                  zIndexInt: -1,
                ),
            },
            polylines: {
              if (widget.terrain && points.length >= 2)
                g.Polyline(
                  polylineId: const g.PolylineId('route_border'),
                  points: [
                    for (final p in points) g.LatLng(p.latitude, p.longitude),
                  ],
                  width: 9,
                  color: Colors.white,
                  zIndex: 0,
                ),
              if (points.length >= 2)
                g.Polyline(
                  polylineId: const g.PolylineId('route'),
                  points: [
                    for (final p in points) g.LatLng(p.latitude, p.longitude),
                  ],
                  width: 5,
                  zIndex: 1,
                  color: const Color(0xFF1769EA),
                ),
            },
            padding: widget.padding,
            zoomControlsEnabled: widget.interactive,
            scrollGesturesEnabled: widget.interactive,
            zoomGesturesEnabled: widget.interactive,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
          ),
        ),
      ),
    );
  }
}

/// Full-screen "Trip Plan - Map View" from the approved journey: the map with a
/// bottom list of the route by day.
final class TripMapScreen extends StatelessWidget {
  const TripMapScreen({
    super.key,
    required this.title,
    required this.stops,
    this.encodedPolyline,
    this.summary,
  });

  final String title;
  final List<MapStop> stops;
  final String? encodedPolyline;

  /// e.g. "3 places · 9.3 km · 3–4 hr".
  final String? summary;

  @override
  Widget build(BuildContext context) {
    final controller = TripMapController();
    final byDay = <int, List<MapStop>>{};
    for (final stop in stops) {
      byDay.putIfAbsent(stop.day, () => []).add(stop);
    }
    final days = byDay.keys.toList()..sort();
    final numbers = {for (var i = 0; i < stops.length; i++) stops[i]: i + 1};

    return Theme(
      data: tripPlanningTheme(context),
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Stack(
          children: [
            Positioned.fill(
              child: TripMap(
                stops: stops,
                encodedPolyline: encodedPolyline,
                height: double.infinity,
                controller: controller,
                mapPadding: EdgeInsets.only(
                  bottom: MediaQuery.sizeOf(context).height * 0.34,
                ),
                onStopTap: (stop) =>
                    controller.move(stop.latitude, stop.longitude),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Card(
                  margin: const EdgeInsets.all(12),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.38,
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(14),
                      children: [
                        Text(
                          'Trip Route (${stops.length} ${stops.length == 1 ? 'place' : 'places'})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        if (summary != null) Text(summary!),
                        const SizedBox(height: 8),
                        for (final day in days) ...[
                          Text(
                            'Day $day',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: dayColor(day),
                            ),
                          ),
                          for (final stop in byDay[day]!)
                            Builder(
                              builder: (context) {
                                return ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    radius: 13,
                                    backgroundColor: dayColor(day),
                                    child: Text(
                                      stop.markerText ?? '${numbers[stop]}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  title: Text(stop.label),
                                  trailing: const Icon(
                                    Icons.my_location,
                                    size: 18,
                                  ),
                                  onTap: () => controller.move(
                                    stop.latitude,
                                    stop.longitude,
                                  ),
                                );
                              },
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
