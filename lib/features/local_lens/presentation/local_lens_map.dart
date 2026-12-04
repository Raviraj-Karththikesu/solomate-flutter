import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../domain/local_lens_models.dart';

/// Small read-only map with the experience's pin (OpenStreetMap tiles, no key).
/// Shows nothing when the provider set no pin and no place is linked.
final class LocalLensMap extends StatelessWidget {
  const LocalLensMap({super.key, required this.listing, this.height = 180});

  final LocalLensListing listing;
  final double height;

  @override
  Widget build(BuildContext context) {
    final lat = listing.latitude;
    final lng = listing.longitude;
    if (lat == null || lng == null) return const SizedBox.shrink();

    final point = LatLng(lat, lng);

    return SizedBox(
      key: Key('local_lens_map_${listing.id}'),
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: FlutterMap(
          options: MapOptions(
            initialCenter: point,
            initialZoom: 15,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.solomate.solomate_flutter',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: point,
                  width: 44,
                  height: 44,
                  alignment: Alignment.topCenter,
                  child: Icon(
                    Icons.location_on,
                    size: 44,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
