import '../config/api_config.dart';

/// Reuses the validated HTTPS API origin.
///
/// The hub path is based on the inspected backend source.
/// Configuration alone does not activate a live connection.
final class RealtimeConfig {
  const RealtimeConfig(this.apiConfig);

  final ApiConfig apiConfig;

  Uri get chatHubUri {
    final origin = apiConfig.origin;

    return Uri(
      scheme: origin.scheme,
      host: origin.host,
      port: origin.hasPort ? origin.port : null,
      pathSegments: const ['hubs', 'chat'],
    );
  }
}
