import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as maps;

import '../../../../core/config/maps_config.dart';
import '../../domain/near_me_models.dart';

/// Only the caller's consented grid is shown, not individual GPS positions.
class NearMeAreaMap extends StatefulWidget {
  const NearMeAreaMap({super.key, required this.area, required this.travelerCount,
    required this.hasMore});

  final NearbyArea area;
  final int? travelerCount;
  final bool hasMore;

  @override
  State<NearMeAreaMap> createState() => _NearMeAreaMapState();
}

class _NearMeAreaMapState extends State<NearMeAreaMap> {
  maps.GoogleMapController? _controller;

  maps.LatLng get _center => maps.LatLng(widget.area.centerLatitude,
    widget.area.centerLongitude);

  Future<void> _centerMap() async {
    try {
      await _controller?.animateCamera(maps.CameraUpdate.newLatLngZoom(_center, 10.5));
    } on Object {
      // The platform map may have been disposed while refreshing consent.
    }
  }

  @override
  Widget build(BuildContext context) {
    final supported = kIsWeb || defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!supported || !MapsConfig.hasGoogleKey) {
      return const Card(child: Padding(padding: EdgeInsets.all(16),
        child: Text('Google Maps is unavailable on this device or build. You can still view matching travelers below.')));
    }
    final area = widget.area;
    final count = widget.travelerCount;
    final label = count == null ? 'Refreshing travelers…' :
      '${widget.hasMore ? 'At least ' : ''}$count ${count == 1 ? 'traveler' : 'travelers'} in this area';
    if (area.south < -85 || area.north > 85) {
      return const Text('Map view is unavailable for this area. Use List View.');
    }
    final east = area.east >= 180 ? 179.999999 : area.east;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(height: 320, child: ClipRRect(borderRadius: BorderRadius.circular(16),
        child: maps.GoogleMap(
          initialCameraPosition: maps.CameraPosition(target: _center, zoom: 10.5),
          onMapCreated: (controller) { if (mounted) setState(() => _controller = controller); },
          myLocationEnabled: false,
          myLocationButtonEnabled: false,
          mapToolbarEnabled: false,
          compassEnabled: false,
          tiltGesturesEnabled: false,
          rotateGesturesEnabled: false,
          polygons: {maps.Polygon(
            polygonId: const maps.PolygonId('shared_area'),
            points: [maps.LatLng(area.south, area.west), maps.LatLng(area.north, area.west),
              maps.LatLng(area.north, east), maps.LatLng(area.south, east)],
            fillColor: const Color(0x33238B57),
            strokeColor: const Color(0xFF087D46), strokeWidth: 3,
          )},
          markers: {if (count != null && count > 0) maps.Marker(
            markerId: const maps.MarkerId('area_group'), position: _center,
            icon: maps.BitmapDescriptor.defaultMarkerWithHue(maps.BitmapDescriptor.hueGreen),
            infoWindow: maps.InfoWindow(title: label, snippet: 'Area centre — not a GPS location'),
          )},
        ),
      )),
      Row(children: [Expanded(child: Text(label)),
        IconButton(onPressed: _controller == null ? null : _centerMap,
          tooltip: 'Centre shared area', icon: const Icon(Icons.center_focus_strong)),
      ]),
    ]);
  }
}
