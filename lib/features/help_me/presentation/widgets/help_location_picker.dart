import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../trip_planning/domain/trip_models.dart';
import '../../../trip_planning/presentation/trip_map.dart';
import '../../domain/help_location.dart';
import '../../infrastructure/device_location.dart';

String describeLocationProblem(DeviceLocationProblem problem) =>
    switch (problem) {
      DeviceLocationProblem.permissionDenied =>
        'Location permission was not given, so your position was not read. '
            'You can choose the nearest place below instead.',
      DeviceLocationProblem.permissionDeniedForever =>
        'Location permission is blocked for SoloMate. Allow it in your '
            'device or browser settings to use your position, or choose the '
            'nearest place below.',
      DeviceLocationProblem.serviceDisabled =>
        'Location services are turned off on this device. Turn them on, or '
            'choose the nearest place below.',
      DeviceLocationProblem.timeout =>
        'Your position could not be read in time. Try again outdoors, or '
            'choose the nearest place below.',
      DeviceLocationProblem.unavailable =>
        'Your position is not available right now. Try again, or choose the '
            'nearest place below.',
    };

/// "Where are you?": a real GPS reading on request, or a place picked by hand.
///
/// Nothing is read until the traveler taps the button. A GPS fix is confirmed on
/// a map with its accuracy; a hand-picked place is labelled as such. Neither is
/// ever replaced by a made-up position.
final class HelpLocationPicker extends StatefulWidget {
  const HelpLocationPicker({
    super.key,
    required this.onChanged,
    this.onCleared,
    this.provider = const GeolocatorLocationProvider(),
    this.helperNote = 'Matching uses this point. Only an assigned helper can access the shared destination.',
  });

  final ValueChanged<HelpLocation> onChanged;
  final VoidCallback? onCleared;
  final DeviceLocationProvider provider;
  final String helperNote;

  @override
  State<HelpLocationPicker> createState() => _HelpLocationPickerState();
}

final class _HelpLocationPickerState extends State<HelpLocationPicker> {
  TripAnchor? _place;
  HelpLocation? _gps;
  DeviceLocationProblem? _problem;
  bool _reading = false;

  Future<void> _useGps() async {
    setState(() {
      _reading = true;
      _problem = null;
    });

    final result = await widget.provider.current();
    if (!mounted) return;

    if (result.hasFix) {
      final location = HelpLocation.fromGps(
        latitude: result.latitude!,
        longitude: result.longitude!,
        accuracyMeters: result.accuracyMeters!,
        capturedAt: result.capturedAt ?? DateTime.now(),
      );
      setState(() {
        _gps = location;
        _reading = false;
      });
      widget.onChanged(location);
    } else {
      setState(() {
        _problem = result.problem;
        _reading = false;
      });
    }
  }

  void _useChosen(TripAnchor place) {
    setState(() {
      _place = place;
      _gps = null;
    });
    widget.onChanged(HelpLocation.chosen(place));
  }

  @override
  Widget build(BuildContext context) {
    final gps = _gps;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText('Where are you?', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
          key: const Key('use_my_location'),
          onPressed: _reading ? null : _useGps,
          icon: _reading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location),
          label: Text(
            _reading
                ? 'Reading your position...'
                : gps == null
                ? 'Use my current location'
                : 'Update my current location',
          ),
          ),
        ),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              describeLocationProblem(_problem!),
              key: const Key('location_problem'),
              style: TextStyle(color: scheme.error, fontSize: 13),
            ),
          ),
        if (gps != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('gps_summary'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Using your device location (accuracy about '
                  '${gps.accuracyMeters?.round()} m).',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text('${gps.label}. ${widget.helperNote}'),
                if (gps.isLowAccuracy)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'This reading is not very accurate. Moving outdoors and '
                      'updating it will help.',
                      key: const Key('low_accuracy'),
                      style: TextStyle(color: scheme.error, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TripMap(
            key: ValueKey('${gps.latitude},${gps.longitude}'),
            stops: [
              MapStop(
                label: 'Your location',
                latitude: gps.latitude,
                longitude: gps.longitude,
              ),
            ],
            height: 150,
            interactive: false,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('choose_place_instead'),
              onPressed: () {
                setState(() { _gps = null; _place = null; });
                widget.onCleared?.call();
              },
              child: const Text('Choose a place instead'),
            ),
          ),
        ] else ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<TripAnchor>(
            key: const Key('place_dropdown'),
            initialValue: _place,
            isExpanded: true,
            decoration: InputDecoration(
              label: AppText('Or choose the nearest place (not GPS)'),
              helperText: widget.helperNote,
              helperMaxLines: 6,
            ),
            items: [
              for (final anchor in TripAnchor.all)
                DropdownMenuItem(value: anchor, child: Text(anchor.name)),
            ],
            onChanged: (value) { if (value != null) _useChosen(value); },
          ),
        ],
      ],
    );
  }
}
