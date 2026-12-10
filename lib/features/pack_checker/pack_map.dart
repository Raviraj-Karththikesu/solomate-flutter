import 'package:flutter/material.dart';

import '../../core/theme/solo_colors.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:google_maps_flutter/google_maps_flutter.dart' as g;

import 'location_preview.dart';
import 'item_sheets.dart';
import 'pack_models.dart';
import 'pack_store.dart';
import 'pack_style.dart';

class PackMap extends StatefulWidget {
  const PackMap(
    this.store, {
    super.key,
    required this.onAlerts,
    required this.locate,
    required this.gpsStatus,
  });
  final PackStore store;
  final VoidCallback onAlerts;
  final Future<void> Function() locate;
  final String gpsStatus;
  @override
  State<PackMap> createState() => _PackMapState();
}

class _PackMapState extends State<PackMap> {
  String selection = 'stay';
  g.GoogleMapController? controller;
  Future<String?> label(String title, String value) async {
    String draft = value;
    return packSheet<String>(
      context,
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PackHeading(title),
          TextFormField(
            initialValue: value,
            autofocus: true,
            maxLength: 100,
            onChanged: (v) => draft = v,
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, draft.trim()),
            child: const AppText('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> editStay() async {
    final store = widget.store, t = store.trip!;
    final result = await label('Accommodation name', t.stay);
    if (!mounted || result == null || result.isEmpty) return;
    if (result != t.stay) {
      t.stay = result;
      t.stayPoint = store.recentPhone;
    }
    store.save();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store, t = s.trip!;
    final safeItems = t.items
        .where((i) => i.status == PackStatus.atStay)
        .map((i) => i.name)
        .join(', ');
    final pins = <String, (String, PackPoint)>{
      if (t.stayPoint != null) 'stay': (t.stay, t.stayPoint!),
      if (s.recentPhone != null) 'phone': ('Your phone', s.recentPhone!),
      for (final i in t.items)
        if (i.point != null) i.id: (i.name, i.point!),
    };
    final selected =
        pins[selection] ?? (pins.isEmpty ? null : pins.values.first);
    g.LatLng coord(PackPoint p) => g.LatLng(p.lat, p.lng);
    final maps = nativePackMapAvailable;
    void select(String id) {
      setState(() => selection = id);
      final p = pins[id];
      if (p != null) {
        controller?.animateCamera(g.CameraUpdate.newLatLng(coord(p.$2)));
      }
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'What are you doing now?',
          style: TextStyle(
            color: ink,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final m in TravelMode.values) ...[
              if (m.index > 0) const SizedBox(width: 8),
              Expanded(
                child: _ModeTile(
                  mode: m,
                  selected: t.mode == m,
                  onTap: () {
                    s.mode(m);
                    if (m == TravelMode.checkout) widget.onAlerts();
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(switch (t.mode) {
          TravelMode.stay => 'Staying in: items marked In Use are watched. Leaving the stay area flags them.',
          TravelMode.out => 'Out and about: items At Stay are safe. Take what you marked With Me.',
          TravelMode.checkout => 'Checking out: every item must be packed, with you or left on purpose.',
        }, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        PackBox(
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  stayImage,
                  width: 78,
                  height: 70,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.stay,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      t.mode == TravelMode.stay
                          ? 'Safe Stay Active'
                          : t.mode.label,
                      style: TextStyle(color: forest),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit accommodation',
                onPressed: editStay,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          padding: 10,
        ),
        const PackHeading('Trip map'),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 210,
            child: maps && selected != null
                ? g.GoogleMap(
                    initialCameraPosition: g.CameraPosition(
                      target: coord(selected.$2),
                      zoom: 15,
                    ),
                    onMapCreated: (v) => controller = v,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    mapToolbarEnabled: false,
                    circles: {
                      if (t.stayPoint != null)
                        g.Circle(
                          circleId: const g.CircleId('stay'),
                          center: coord(t.stayPoint!),
                          radius: PackStore.radiusMeters,
                          fillColor: emerald.withValues(alpha: .2),
                          strokeColor: forest,
                          strokeWidth: 2,
                        ),
                    },
                    markers: {
                      for (final e in pins.entries)
                        g.Marker(
                          markerId: g.MarkerId(e.key),
                          position: coord(e.value.$2),
                          infoWindow: g.InfoWindow(title: e.value.$1),
                          onTap: () => setState(() => selection = e.key),
                        ),
                    },
                  )
                : SchematicMap(
                    label: maps
                        ? 'No recorded coordinates'
                        : 'Development map preview',
                    safeRadius: t.stayPoint != null,
                  ),
          ),
        ),
        if (pins.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final e in pins.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: ChoiceChip(
                      label: Text(e.value.$1),
                      selected: e.key == selection,
                      onSelected: (_) => select(e.key),
                    ),
                  ),
              ],
            ),
          ),
        if (selected != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.place, color: forest),
            title: Text(selected.$1),
            subtitle: Text(
              '${selected.$2.lat.toStringAsFixed(4)}, ${selected.$2.lng.toStringAsFixed(4)}',
            ),
            trailing: IconButton(
              tooltip: 'Navigate to location',
              icon: const Icon(Icons.directions),
              onPressed: () => navigateTo(context, selected.$2),
            ),
          ),
        const Text(
          'Item pins record your phone’s location when you update an item.',
        ),
        TextButton.icon(
          onPressed: () async {
            await widget.locate();
            if (mounted && s.recentPhone != null) {
              setState(() => selection = 'phone');
              controller?.animateCamera(
                g.CameraUpdate.newLatLng(coord(s.recentPhone!)),
              );
            }
          },
          icon: const Icon(Icons.my_location),
          label: const AppText('Current location'),
        ),
        if (widget.gpsStatus.isNotEmpty) Text(widget.gpsStatus),
        if (s.recentPhone != null)
          TextButton(
            onPressed: () {
              t.stayPoint = s.recentPhone;
              s.save();
              select('stay');
            },
            child: const Text('Set accommodation at current location'),
          ),
        const PackHeading('Departure details'),
        PackBox(
          Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Expected checkout'),
                subtitle: Text(stamp(context, t.checkout)),
                trailing: const Icon(Icons.edit_calendar),
                onTap: () async {
                  final date = await pickPackTime(context, t.checkout);
                  if (mounted && date != null) {
                    t.checkout = date;
                    s.save();
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const AppText('Manual location'),
                subtitle: Text(
                  t.manualPlace.isEmpty
                      ? 'Add a place name when GPS is unavailable'
                      : t.manualPlace,
                ),
                trailing: const Icon(Icons.edit_location_alt_outlined),
                onTap: () async {
                  final place = await label('Manual location', t.manualPlace);
                  if (mounted && place != null) {
                    t.manualPlace = place;
                    s.save();
                  }
                },
              ),
              if (t.items.any((i) => i.status == PackStatus.inUse))
                OutlinedButton.icon(
                  icon: const Icon(Icons.directions_walk),
                  label: const Text('Confirm departure manually'),
                  onPressed: () async {
                    if (await confirmItem(
                          context,
                          'Leaving this location?',
                          'Review items still marked In Use.',
                          'Review items',
                        ) &&
                        mounted) {
                      s.manualDeparture();
                      widget.onAlerts();
                    }
                  },
                ),
            ],
          ),
        ),
        const PackHeading('Safely at your stay'),
        PackBox(
          Text(safeItems.isEmpty ? 'No items marked At Stay.' : safeItems),
        ),
      ],
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.mode,
    required this.selected,
    required this.onTap,
  });
  final TravelMode mode;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final color = [emerald, blue, orange][mode.index];
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? tint(color) : SoloColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? color : SoloColors.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                [Icons.bed, Icons.directions_walk, Icons.luggage][mode.index],
                color: selected ? color : SoloColors.textMuted,
              ),
              const SizedBox(height: 4),
              Text(
                mode.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
