import 'dart:async';

import 'package:app_settings/app_settings.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Reports whether the phone has any network (Wi-Fi, mobile data, …).
abstract interface class NetworkStatus {
  Future<bool> isOnline();
  Stream<bool> get changes;
}

final class DeviceNetworkStatus implements NetworkStatus {
  const DeviceNetworkStatus();

  static bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  @override
  Future<bool> isOnline() async {
    try {
      return _online(await Connectivity().checkConnectivity());
    } on Object {
      return true; // Unknown: don't warn.
    }
  }

  @override
  Stream<bool> get changes {
    try {
      return Connectivity().onConnectivityChanged.map(_online);
    } on Object {
      return const Stream<bool>.empty();
    }
  }
}

/// Shows "No internet connection" across the top of every screen while the
/// phone is offline, with a button to the phone's Wi-Fi / mobile data panel.
/// Android grants internet access to apps automatically; what a traveler
/// may need to do is switch Wi-Fi or mobile data on.
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({
    super.key,
    required this.child,
    this.network = const DeviceNetworkStatus(),
  });

  final Widget child;
  final NetworkStatus network;

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  bool _offline = false;
  StreamSubscription<bool>? _subscription;

  @override
  void initState() {
    super.initState();
    widget.network.isOnline().then((online) {
      if (mounted) setState(() => _offline = !online);
    });
    _subscription = widget.network.changes.listen(
      (online) {
        if (mounted) setState(() => _offline = !online);
      },
      onError: (Object _) {},
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _openSettings() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await AppSettings.openAppSettingsPanel(
          AppSettingsPanelType.internetConnectivity,
        );
      } else {
        await AppSettings.openAppSettings(type: AppSettingsType.wifi);
      }
    } on Object {
      // No settings screen available; the message still explains what to do.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_offline) return widget.child;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: scheme.errorContainer,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Icon(Icons.wifi_off, color: scheme.onErrorContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No internet connection. Turn on Wi-Fi or mobile data.',
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                  TextButton(
                    onPressed: _openSettings,
                    child: const Text('Settings'),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
