import 'package:flutter/material.dart';

import 'solo_palette.dart';

/// Light/dark aware colours of the Home design, for screens that paint their
/// own surfaces and text instead of relying on Material defaults.
///
/// Light values are exactly the Home palette ([SoloPalette]); dark values match
/// [SoloTheme.dark]. [SoloColorsScope] keeps them in step with the active theme
/// and rebuilds the tree when the traveler switches between light and dark.
abstract final class SoloColors {
  static bool _dark = false;

  static bool get isDark => _dark;

  /// Page background (Home cream).
  static Color get background =>
      _dark ? const Color(0xFF0E1814) : SoloPalette.cream;

  /// Cards, sheets, inputs and other raised surfaces.
  static Color get surface =>
      _dark ? const Color(0xFF16231D) : SoloPalette.white;

  /// Soft green panels, chips and selected rows (Home sage).
  static Color get surfaceMuted =>
      _dark ? const Color(0xFF1F3A2B) : SoloPalette.sage;

  static Color get border =>
      _dark ? const Color(0xFF2B3C33) : SoloPalette.border;

  /// Main text and headings.
  static Color get text =>
      _dark ? const Color(0xFFE7F0EA) : SoloPalette.darkForest;

  /// Secondary text, captions and hints.
  static Color get textMuted =>
      _dark ? const Color(0xFFB4C4BA) : SoloPalette.mutedText;

  /// Brand green for headers, filled buttons, icons and links. Readable as text
  /// on the dark background and behind white text in both modes.
  static Color get brand =>
      _dark ? const Color(0xFF2F8556) : SoloPalette.forest;

  @visibleForTesting
  static void debugSetDark(bool dark) => _dark = dark;
}

/// Place directly under [MaterialApp] (its `builder`). Applies the theme's
/// brightness to [SoloColors] and repaints every screen when it changes.
final class SoloColorsScope extends StatefulWidget {
  const SoloColorsScope({super.key, required this.child});

  final Widget child;

  @override
  State<SoloColorsScope> createState() => _SoloColorsScopeState();
}

final class _SoloColorsScopeState extends State<SoloColorsScope> {
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark != SoloColors._dark) {
      SoloColors._dark = dark;
      // Widgets read SoloColors directly, so rebuild everything below once.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void rebuild(Element element) {
          element.markNeedsBuild();
          element.visitChildren(rebuild);
        }

        (context as Element).visitChildren(rebuild);
      });
    }
    return widget.child;
  }
}
