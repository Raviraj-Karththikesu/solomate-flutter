import 'package:flutter/material.dart';

import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';

/// Decodes a Google encoded polyline into (latitude, longitude) pairs.
List<(double, double)> decodePolyline(String encoded) {
  final points = <(double, double)>[];
  var index = 0;
  var lat = 0;
  var lng = 0;

  int nextValue() {
    var result = 0;
    var shift = 0;
    int byte;

    do {
      if (index >= encoded.length) {
        throw const FormatException('Truncated polyline.');
      }
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);

    // Not ~(result >> 1): dart2js returns an unsigned 32-bit value for ~, which
    // turned every negative delta into ~4.29 billion on web.
    return (result & 1) != 0 ? -(result >> 1) - 1 : result >> 1;
  }

  while (index < encoded.length) {
    lat += nextValue();
    lng += nextValue();
    points.add((lat / 1e5, lng / 1e5));
  }

  return points;
}

/// Draws the route geometry the server actually returned. It is a plain line
/// scaled to the box, not a basemap, so it is labelled as a route outline. No
/// geometry means nothing is drawn: a mock line is never presented as real.
final class RouteMapPreview extends StatelessWidget {
  const RouteMapPreview({super.key, required this.encodedPolyline});

  final String? encodedPolyline;

  @override
  Widget build(BuildContext context) {
    final encoded = encodedPolyline;
    List<(double, double)> points = const [];

    if (encoded != null && encoded.isNotEmpty) {
      try {
        points = decodePolyline(encoded);
      } on FormatException {
        points = const [];
      }
    }

    if (points.length < 2) {
      return const SizedBox.shrink();
    }

    return Semantics(
      label: 'Route outline for your trip',
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          color: SoloPalette.sage,
          borderRadius: BorderRadius.circular(SoloRadius.lg),
          border: Border.all(color: SoloPalette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _RoutePainter(points))),
            const Positioned(
              left: SoloSpacing.sm,
              bottom: SoloSpacing.xs,
              child: Text(
                'Route outline (driving)',
                style: TextStyle(fontSize: 11, color: SoloPalette.mutedText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _RoutePainter extends CustomPainter {
  _RoutePainter(this.points);

  final List<(double, double)> points;

  @override
  void paint(Canvas canvas, Size size) {
    var minLat = points.first.$1;
    var maxLat = minLat;
    var minLng = points.first.$2;
    var maxLng = minLng;

    for (final (lat, lng) in points) {
      if (lat < minLat) minLat = lat;
      if (lat > maxLat) maxLat = lat;
      if (lng < minLng) minLng = lng;
      if (lng > maxLng) maxLng = lng;
    }

    const padding = 20.0;
    final width = size.width - padding * 2;
    final height = size.height - padding * 2;
    final spanLat = (maxLat - minLat).abs() < 1e-9 ? 1e-9 : maxLat - minLat;
    final spanLng = (maxLng - minLng).abs() < 1e-9 ? 1e-9 : maxLng - minLng;
    // Equal scale on both axes so the outline keeps its shape.
    final scale = (width / spanLng) < (height / spanLat)
        ? width / spanLng
        : height / spanLat;
    final offsetX = padding + (width - spanLng * scale) / 2;
    final offsetY = padding + (height - spanLat * scale) / 2;

    Offset project((double, double) point) => Offset(
      offsetX + (point.$2 - minLng) * scale,
      offsetY + (maxLat - point.$1) * scale,
    );

    final path = Path()
      ..moveTo(project(points.first).dx, project(points.first).dy);

    for (final point in points.skip(1)) {
      final offset = project(point);
      path.lineTo(offset.dx, offset.dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = SoloPalette.forest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(
      project(points.first),
      6,
      Paint()..color = SoloPalette.emerald,
    );
    canvas.drawCircle(
      project(points.last),
      6,
      Paint()..color = SoloPalette.danger,
    );
  }

  @override
  bool shouldRepaint(covariant _RoutePainter oldDelegate) =>
      oldDelegate.points != points;
}
