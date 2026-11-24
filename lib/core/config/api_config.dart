final class ApiConfig {
  ApiConfig(String origin) : origin = _validateOrigin(origin);

  final Uri origin;

  static ApiConfig? fromEnvironment() {
    const value = String.fromEnvironment('SOLOMATE_API_ORIGIN');

    return value.isEmpty ? null : ApiConfig(value);
  }

  static Uri _validateOrigin(String value) {
    final uri = Uri.tryParse(value);

    if (value != value.trim() ||
        uri == null ||
        uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.authority.contains('@') ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.port <= 0 ||
        uri.port > 65535) {
      throw const FormatException('Invalid HTTPS API origin.');
    }

    return uri;
  }

  static final _safeSegment = RegExp(r'^[A-Za-z0-9_-]+$');

  Uri endpoint(List<String> segments, {Map<String, String>? query}) {
    if (segments.isEmpty ||
        segments.any(
          (segment) => _safeSegment.firstMatch(segment)?.group(0) != segment,
        )) {
      throw const FormatException('Invalid API route segments.');
    }

    return Uri(
      scheme: origin.scheme,
      host: origin.host,
      port: origin.hasPort ? origin.port : null,
      pathSegments: ['api', ...segments],
      queryParameters: query,
    );
  }
}
