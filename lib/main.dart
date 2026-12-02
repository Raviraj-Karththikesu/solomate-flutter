import 'package:flutter/material.dart';

import 'app/solo_app.dart';
import 'core/config/dev_certificate.dart';
import 'core/config/google_maps_loader.dart';
import 'core/config/maps_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  trustDevelopmentCertificateIfConfigured();
  await loadGoogleMapsIfConfigured(MapsConfig.googleApiKey);
  runApp(const SoloApp());
}
