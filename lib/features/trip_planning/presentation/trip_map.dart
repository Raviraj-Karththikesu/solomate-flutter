import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as g;
import 'package:latlong2/latlong.dart';

import '../../../core/config/maps_config.dart';
import 'route_map_preview.dart' show decodePolyline;

/// One numbered place on the trip map.
final class MapStop {
  const MapStop({
    required this.label,
    required this.latitude,
    required this.longitude,
    this.day = 1,
  });

  final String label;
  final double latitude;
  final double longitude;
  final int day;

  LatLng get point => LatLng(latitude, longitude);
}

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

/// A real, pannable and zoomable map (OpenStreetMap tiles). Stops are numbered
/// pins coloured by day. The line follows the server's driving route when one
/// exists; otherwise a dashed straight line joins the stops in order and says
/// so, so an outline is never presented as a driving route.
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
  });

  /// Space the Google map keeps clear (for example under a bottom sheet).
  final EdgeInsets mapPadding;
  final List<MapStop> stops;
  final String? encodedPolyline;
  final double height;
  final bool interactive;
  final ValueChanged<MapStop>? onStopTap;
  final TripMapController? controller;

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
          )
        : _OsmTripMap(
            stops: stops,
            encodedPolyline: encodedPolyline,
            height: height,
            interactive: interactive,
            onStopTap: onStopTap,
            controller: controller,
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
  });

  final List<MapStop> stops;
  final String? encodedPolyline;
  final double height;
  final bool interactive;
  final ValueChanged<MapStop>? onStopTap;
  final TripMapController? controller;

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

    final line =
        TripMap.routeOf(encodedPolyline) ??
        [for (final stop in stops) stop.point];
    final hasDrivingRoute =
        encodedPolyline != null && encodedPolyline.isNotEmpty;
    final points = [for (final stop in stops) stop.point];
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
                      color: const Color(0xFF073F2C),
                      pattern: hasDrivingRoute
                          ? const StrokePattern.solid()
                          : StrokePattern.dashed(segments: const [10, 8]),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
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
                              '${i + 1}',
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
  });

  final List<MapStop> stops;
  final String? encodedPolyline;
  final double height;
  final bool interactive;
  final ValueChanged<MapStop>? onStopTap;
  final TripMapController? controller;
  final EdgeInsets padding;

  @override
  State<_GoogleTripMap> createState() => _GoogleTripMapState();
}

final class _GoogleTripMapState extends State<_GoogleTripMap> {
  g.GoogleMapController? _map;

  /// Bounds of the whole route when there is one, otherwise of the stops.
  g.LatLngBounds _bounds() {
    final route = TripMap.routeOf(widget.encodedPolyline);
    final points = route ?? [for (final stop in widget.stops) stop.point];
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
    final points = route ?? [for (final stop in stops) stop.point];

    return Semantics(
      label: 'Google map of your trip with ${stops.length} places',
      child: SizedBox(
        height: widget.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: g.GoogleMap(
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
                    title: '${i + 1}. ${stops[i].label}',
                    snippet: 'Day ${stops[i].day}',
                  ),
                  icon: g.BitmapDescriptor.defaultMarkerWithHue(
                    HSVColor.fromColor(dayColor(stops[i].day)).hue,
                  ),
                  onTap: widget.onStopTap == null
                      ? null
                      : () => widget.onStopTap!(stops[i]),
                ),
            },
            polylines: {
              if (points.length >= 2)
                g.Polyline(
                  polylineId: const g.PolylineId('route'),
                  points: [
                    for (final p in points) g.LatLng(p.latitude, p.longitude),
                  ],
                  width: 4,
                  color: const Color(0xFF073F2C),
                  // A dashed line means a straight outline, never a driving route.
                  patterns: route == null
                      ? [g.PatternItem.dash(18), g.PatternItem.gap(12)]
                      : const [],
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
    var number = 0;

    return Scaffold(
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
                              number++;
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  radius: 13,
                                  backgroundColor: dayColor(day),
                                  child: Text(
                                    '$number',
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
    );
  }
}
