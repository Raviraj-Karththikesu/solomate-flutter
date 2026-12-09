
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'main.dart' as app;

Future<void> main() async {
  const certificate = String.fromEnvironment(
    'SOLOMATE_DEV_CERT',
  );

  const apiOrigin = String.fromEnvironment(
    'SOLOMATE_API_ORIGIN',
    defaultValue: 'https://localhost:7120',
  );

  if (kDebugMode && Platform.isAndroid) {
    HttpClient? client;

    try {
      if (certificate.isEmpty) {
        throw StateError('Development certificate missing');
      }

      SecurityContext.defaultContext
          .setTrustedCertificatesBytes(
        base64Decode(certificate),
      );

      debugPrint('DEV CERTIFICATE: Loaded');
      debugPrint('API ORIGIN: $apiOrigin');

      client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 10);

      final request = await client.getUrl(
        Uri.parse('$apiOrigin/swagger/index.html'),
      );

      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );

      debugPrint('BACKEND HTTP STATUS: ${response.statusCode}');

      await response.drain<void>();

    } catch (error) {
      debugPrint('BACKEND CONNECTION ERROR: $error');
    } finally {
      client?.close(force: true);
    }
  }

  app.main();
}
