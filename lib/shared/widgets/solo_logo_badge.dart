import 'package:flutter/material.dart';

/// The SoloMate logo (transparent background) sized for headers and app bars.
final class SoloLogoBadge extends StatelessWidget {
  const SoloLogoBadge({super.key, this.size = 42});

  static const asset = 'assets/branding/logo/solomate_logo_transparent.png';

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        asset,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: 'SoloMate',
      ),
    );
  }
}
