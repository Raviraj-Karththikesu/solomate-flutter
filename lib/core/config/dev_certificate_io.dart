import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

void trustDevelopmentCertificate(String pemBase64) {
  if (!kDebugMode || pemBase64.isEmpty) return;

  final bytes = base64Decode(pemBase64);
  HttpOverrides.global = _DevCertificateOverrides(bytes);
}

final class _DevCertificateOverrides extends HttpOverrides {
  _DevCertificateOverrides(this._pem);

  final List<int> _pem;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    // Keep the default roots and add exactly this certificate.
    final trusted = context ?? SecurityContext(withTrustedRoots: true);
    trusted.setTrustedCertificatesBytes(_pem);

    return super.createHttpClient(trusted);
  }
}
