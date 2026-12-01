import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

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
  });

  final List<MapStop> stops;
  final String? encodedPolyline;
  final double height;
  final bool interactive;
  final ValueChanged<MapStop>? onStopTap;
  final MapController? controller;

  List<LatLng> _route() {
    final encoded = encodedPolyline;

    if (encoded != null && encoded.isNotEmpty) {
      try {
        final points = decodePolyline(encoded);
        if (points.length >= 2) {
          return [for (final (lat, lng) in points) LatLng(lat, lng)];
        }
      } on FormatException {
        // Falls through to the straight outline below.
      }
    }

    return [for (final stop in stops) stop.point];
  }

  @override
  Widget build(BuildContext context) {
    if (stops.isEmpty) return const SizedBox.shrink();

    final line = _route();
    final hasDrivingRoute = encodedPolyline != null && encodedPolyline!.isNotEmpty;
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
                            : () => onStopTap!(stops[i]),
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
                  TextSourceAttribution('© OpenStreetMap contributors'),
                  if (!hasDrivingRoute && stops.length > 1)
                    TextSourceAttribution('Straight-line outline, not a driving route'),
                ],
              ),
            ],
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
    final controller = MapController();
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
              onStopTap: (stop) => controller.move(stop.point, 14),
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
                                trailing: const Icon(Icons.my_location, size: 18),
                                onTap: () => controller.move(stop.point, 14),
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
