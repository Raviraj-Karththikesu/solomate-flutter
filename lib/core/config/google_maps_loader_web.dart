import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Adds the Google Maps JavaScript API script once and waits for it to load.
/// The key is passed in from the build configuration, never stored in HTML.
Future<void> loadGoogleMaps(String apiKey) async {
  if (apiKey.isEmpty) return;
  if (web.document.getElementById('google-maps-js') != null) return;

  final completer = Completer<void>();
  final script = web.HTMLScriptElement()
    ..id = 'google-maps-js'
    ..async = true
    ..src =
        'https://maps.googleapis.com/maps/api/js?key=${Uri.encodeComponent(apiKey)}&loading=async';

  script.onload = ((web.Event _) {
    if (!completer.isCompleted) completer.complete();
  }).toJS;
  script.onerror = ((web.Event _) {
    if (!completer.isCompleted) {
      completer.completeError(StateError('Google Maps failed to load.'));
    }
  }).toJS;

  web.document.head!.append(script);

  try {
    await completer.future.timeout(const Duration(seconds: 15));
  } on Object {
    // The map screens fall back to the labelled OpenStreetMap view.
  }
}
