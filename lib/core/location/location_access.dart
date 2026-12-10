import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

/// The app's navigator, so location prompts can be shown from any feature.
final GlobalKey<NavigatorState> soloNavigatorKey = GlobalKey<NavigatorState>();

/// Asks for location the moment a feature needs it, the standard Android way:
///
/// 1. Phone location switched off → explain, then open the location switch.
/// 2. Not asked yet (or "Don't allow" once) → Android's own dialog:
///    "While using the app" / "Only this time" / "Don't allow".
/// 3. Blocked (after "Don't allow" twice) → explain how to allow it again
///    and open SoloMate's Settings page.
///
/// After Settings the traveler comes back to the same screen and the action
/// carries on if they allowed it. Returns whether location can be used now.
abstract final class LocationAccessGuide {
  /// [purpose] completes "… to [purpose]", e.g. "find helpers near you".
  /// With [interactive] false nothing is shown or asked; it only checks.
  static Future<bool> ensure({
    required String purpose,
    bool interactive = true,
  }) async {
    // Browsers show their own prompt when the position is read.
    if (kIsWeb) return true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!interactive) return false;
        final open = await _explain(
          icon: Icons.location_off_outlined,
          title: 'Turn on location',
          message:
              "Your phone's location is switched off. Turn it on to $purpose.",
          action: 'Turn on',
        );
        if (!open) return false;
        await _visitSettings(Geolocator.openLocationSettings);
        if (!await Geolocator.isLocationServiceEnabled()) return false;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && interactive) {
        permission = await Geolocator.requestPermission();
      }
      if (_granted(permission)) return true;

      if (permission == LocationPermission.deniedForever && interactive) {
        final open = await _explain(
          icon: Icons.location_on_outlined,
          title: 'Allow location for SoloMate',
          message:
              'Location is turned off for SoloMate. To $purpose, open '
              'Settings, tap Permissions > Location and choose '
              '"Allow only while using the app".',
          action: 'Open Settings',
        );
        if (!open) return false;
        await _visitSettings(Geolocator.openAppSettings);
        return _granted(await Geolocator.checkPermission());
      }
      return false;
    } on Object {
      return false;
    }
  }

  static bool _granted(LocationPermission permission) =>
      permission == LocationPermission.whileInUse ||
      permission == LocationPermission.always;

  /// Opens a Settings page and waits until the traveler comes back.
  static Future<void> _visitSettings(Future<bool> Function() open) async {
    final back = Completer<void>();
    final listener = AppLifecycleListener(
      onResume: () {
        if (!back.isCompleted) back.complete();
      },
    );
    try {
      final opened = await open();
      if (opened) {
        await back.future.timeout(
          const Duration(minutes: 5),
          onTimeout: () {},
        );
      }
    } on Object {
      // Settings could not be opened; nothing to wait for.
    } finally {
      listener.dispose();
    }
  }

  static Future<bool> _explain({
    required IconData icon,
    required String title,
    required String message,
    required String action,
  }) async {
    final context = soloNavigatorKey.currentContext;
    if (context == null || !context.mounted) return false;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: Icon(icon),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result == true;
  }
}
