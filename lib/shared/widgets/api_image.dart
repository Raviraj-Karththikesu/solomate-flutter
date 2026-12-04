import 'package:flutter/material.dart';

import '../../core/config/api_config.dart';

/// Reads the signed-in user's access token for protected pictures.
/// Set once by the app shell; never stores the token itself.
abstract final class ApiImageAuth {
  static String? Function()? token;
}

/// Image provider for a picture the API returns as a path such as
/// `/api/v1/users/{id}/photo?v=...`. The path is resolved against the API
/// origin only (never another host) and the signed-in user's token is sent.
/// Bundled `assets/...` paths are served from the app itself.
ImageProvider? apiImage(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('assets/')) return AssetImage(url);

  final config = ApiConfig.fromEnvironment();
  if (config == null || !url.startsWith('/api/')) return null;

  final token = ApiImageAuth.token?.call();

  return NetworkImage(
    config.origin.resolve(url).toString(),
    headers: token == null ? null : {'Authorization': 'Bearer $token'},
  );
}

/// Round profile picture with the first letter of the name as fallback
/// (also shown when the traveler has no picture yet).
final class SoloAvatar extends StatelessWidget {
  const SoloAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 24,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String name;
  final String? photoUrl;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final trimmed = name.trim();
    final image = apiImage(photoUrl);

    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? scheme.primaryContainer,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, _) {},
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase(),
        style: TextStyle(
          fontSize: radius * 0.75,
          fontWeight: FontWeight.w800,
          color: foregroundColor ?? scheme.primary,
        ),
      ),
    );
  }
}
