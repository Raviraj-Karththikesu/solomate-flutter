import 'package:flutter/foundation.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as g;

import '../../core/config/maps_config.dart';
import 'pack_models.dart';
import 'pack_style.dart';

bool get nativePackMapAvailable =>
    MapsConfig.hasGoogleKey &&
    !kIsWeb &&
    [
      TargetPlatform.android,
      TargetPlatform.iOS,
    ].contains(defaultTargetPlatform);

Future<void> showRecordedLocation(BuildContext context, PackItem item) {
  final point = item.point!;
  return packSheet(
    context,
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PackHeading(item.name),
        Text('Last recorded · ${stamp(c, item.updated)}'),
        const SizedBox(height: 12),
        if (nativePackMapAvailable)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 200,
              child: g.GoogleMap(
                initialCameraPosition: g.CameraPosition(
                  target: g.LatLng(point.lat, point.lng),
                  zoom: 16,
                ),
                markers: {
                  g.Marker(
                    markerId: g.MarkerId(item.id),
                    position: g.LatLng(point.lat, point.lng),
                  ),
                },
                mapToolbarEnabled: false,
                myLocationButtonEnabled: false,
              ),
            ),
          )
        else
          const SchematicMap(
            label: 'Development map preview',
            icon: Icons.location_on_outlined,
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(item.location),
          subtitle: Text(
            '${point.lat.toStringAsFixed(4)}, ${point.lng.toStringAsFixed(4)}',
          ),
        ),
        FilledButton.icon(
          onPressed: () => navigateTo(c, point),
          icon: const Icon(Icons.directions),
          label: const AppText('Navigate to location'),
        ),
      ],
    ),
  );
}

class SchematicMap extends StatelessWidget {
  const SchematicMap({
    super.key,
    required this.label,
    this.icon = Icons.hotel_outlined,
    this.safeRadius = false,
  });
  final String label;
  final IconData icon;
  final bool safeRadius;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: CustomPaint(
      painter: const _MapPaper(),
      child: SizedBox(
        height: 180,
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: safeRadius ? 115 : 60,
              height: safeRadius ? 115 : 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: emerald.withValues(alpha: .15),
                border: Border.all(color: emerald),
              ),
              alignment: Alignment.center,
              child: CircleAvatar(
                backgroundColor: forest,
                foregroundColor: Colors.white,
                child: Icon(icon),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 8,
              right: 10,
              child: Align(
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    child: Text(
                      safeRadius ? '$label · 150 m radius' : label,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: forest,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MapPaper extends CustomPainter {
  const _MapPaper();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 180);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 360, 180),
      Paint()..color = const Color(0xffe9efdf),
    );
    for (final patch in [
      const Rect.fromLTWH(-25, -45, 170, 125),
      const Rect.fromLTWH(230, -20, 145, 140),
      const Rect.fromLTWH(105, 120, 120, 85),
    ]) {
      canvas.drawOval(patch, Paint()..color = const Color(0xffcde3bf));
    }
    final river = Path()
      ..moveTo(30, -5)
      ..cubicTo(80, 35, 15, 80, 85, 98)
      ..cubicTo(155, 118, 120, 170, 180, 190);
    canvas.drawPath(
      river,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = const Color(0xffa9d8dc),
    );
    final roads = [
      Path()
        ..moveTo(-12, 138)
        ..cubicTo(90, 110, 170, 30, 372, 68),
      Path()
        ..moveTo(160, -5)
        ..cubicTo(210, 75, 187, 124, 272, 190),
      Path()
        ..moveTo(-5, 30)
        ..quadraticBezierTo(180, 55, 360, 162),
    ];
    for (final road in roads) {
      for (final width in [8.0, 5.0]) {
        canvas.drawPath(
          road,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..color = width == 8 ? const Color(0xffd0d7c7) : Colors.white,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPaper oldDelegate) => false;
}
