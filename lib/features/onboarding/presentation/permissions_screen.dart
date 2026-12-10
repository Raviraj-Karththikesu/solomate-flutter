import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

/// Where the traveler's location access stands.
enum LocationAccessStatus {
  allowed,
  notAsked,
  denied,
  blocked,
  serviceOff,
}

/// The device's location permission (replaceable in tests).
abstract interface class LocationAccess {
  Future<LocationAccessStatus> status();
  Future<LocationAccessStatus> request();
  Future<void> openAppSettings();
  Future<void> openLocationSettings();
}

final class GeolocatorLocationAccess implements LocationAccess {
  const GeolocatorLocationAccess();

  static LocationAccessStatus _map(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccessStatus.allowed,
        LocationPermission.deniedForever => LocationAccessStatus.blocked,
        LocationPermission.unableToDetermine => LocationAccessStatus.notAsked,
        LocationPermission.denied => LocationAccessStatus.notAsked,
      };

  @override
  Future<LocationAccessStatus> status() async {
    final permission = _map(await Geolocator.checkPermission());
    if (permission == LocationAccessStatus.allowed &&
        !await Geolocator.isLocationServiceEnabled()) {
      return LocationAccessStatus.serviceOff;
    }
    return permission;
  }

  @override
  Future<LocationAccessStatus> request() async {
    final asked = _map(await Geolocator.requestPermission());
    if (asked == LocationAccessStatus.notAsked) {
      return LocationAccessStatus.denied;
    }
    return asked == LocationAccessStatus.allowed ? status() : asked;
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}

/// Shown once on this device after the first sign-in: explains what SoloMate
/// uses and asks for location, the one permission it needs up front.
/// Camera, photos and contacts are only asked by the phone at the moment the
/// traveler uses them.
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({
    super.key,
    required this.onDone,
    this.location = const GeolocatorLocationAccess(),
  });

  final VoidCallback onDone;
  final LocationAccess location;

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  LocationAccessStatus? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the phone's Settings: show the new state.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final status = await _safe(widget.location.status);
    if (mounted) setState(() => _status = status);
  }

  Future<LocationAccessStatus> _safe(
    Future<LocationAccessStatus> Function() call,
  ) async {
    try {
      return await call();
    } on Object {
      return LocationAccessStatus.denied;
    }
  }

  Future<void> _onLocationPressed() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      switch (_status) {
        case LocationAccessStatus.blocked:
          await widget.location.openAppSettings();
        case LocationAccessStatus.serviceOff:
          await widget.location.openLocationSettings();
        default:
          final status = await _safe(widget.location.request);
          if (mounted) setState(() => _status = status);
      }
    } on Object {
      // The phone refused to open Settings; nothing else to do.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _locationAction => switch (_status) {
    LocationAccessStatus.allowed => 'Allowed',
    LocationAccessStatus.blocked => 'Open Settings',
    LocationAccessStatus.serviceOff => 'Turn on location',
    LocationAccessStatus.denied => 'Try again',
    _ => 'Allow',
  };

  String? get _locationNote => switch (_status) {
    LocationAccessStatus.blocked =>
      'Location is turned off for SoloMate. Allow it in Settings > Permissions.',
    LocationAccessStatus.serviceOff =>
      'Location is allowed, but your phone\'s location is switched off.',
    LocationAccessStatus.denied =>
      'Without location, Help Me and Near Me can\'t find people near you.',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allowed = _status == LocationAccessStatus.allowed;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                children: [
                  Text(
                    'Set up SoloMate',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'SoloMate works best with access to your location. '
                    'You can change this anytime in your phone\'s Settings.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  _PermissionCard(
                    icon: Icons.location_on_outlined,
                    title: 'Location',
                    description:
                        'Find helpers and travelers near you, share where to '
                        'meet, and show nearby places on the map. Used only '
                        'while you use the app.',
                    note: _locationNote,
                    action: _status == null
                        ? null
                        : allowed
                        ? const _AllowedChip()
                        : FilledButton(
                            onPressed: _busy ? null : _onLocationPressed,
                            child: Text(_locationAction),
                          ),
                  ),
                  const SizedBox(height: 12),
                  const _PermissionCard(
                    icon: Icons.photo_camera_outlined,
                    title: 'Camera and photos',
                    description:
                        'Your phone asks only when you take or choose a photo, '
                        'for example for your profile or in a chat.',
                  ),
                  const SizedBox(height: 12),
                  const _PermissionCard(
                    icon: Icons.contacts_outlined,
                    title: 'Contacts',
                    description:
                        'Never read in the background. Only the one contact '
                        'you pick is shared, when you choose to share one.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: FilledButton(
                key: const Key('permissions-continue'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: widget.onDone,
                child: Text(allowed ? 'Continue' : 'Continue without location'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AllowedChip extends StatelessWidget {
  const _AllowedChip();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle, color: color, size: 20),
        const SizedBox(width: 6),
        Text(
          'Allowed',
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    this.note,
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? note;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              child: Icon(icon),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(description, style: theme.textTheme.bodyMedium),
                  if (note != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      note!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  if (action != null) ...[
                    const SizedBox(height: 12),
                    action!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
