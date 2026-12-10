import 'package:flutter/material.dart';

import 'solo_palette.dart';
import 'solo_tokens.dart';

/// Shared appearance for existing local action feedback (not inbox events).
SnackBarThemeData feedbackSnackBarTheme(ColorScheme colors) =>
    SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.inverseSurface,
      contentTextStyle: TextStyle(color: colors.onInverseSurface, fontSize: 14),
      actionTextColor: colors.inversePrimary,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );

abstract final class SoloTheme {
  static ThemeData get light {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: SoloPalette.forest,
          brightness: Brightness.light,
        ).copyWith(
          primary: SoloPalette.forest,
          onPrimary: SoloPalette.white,
          primaryContainer: SoloPalette.sage,
          onPrimaryContainer: SoloPalette.darkForest,
          secondary: SoloPalette.lime,
          onSecondary: SoloPalette.darkForest,
          secondaryContainer: SoloPalette.sage,
          onSecondaryContainer: SoloPalette.darkForest,
          surface: SoloPalette.white,
          onSurface: SoloPalette.darkForest,
          onSurfaceVariant: SoloPalette.mutedText,
          outline: SoloPalette.controlBorder,
          outlineVariant: SoloPalette.border,
          error: SoloPalette.danger,
          onError: SoloPalette.white,
        );

    final base = ThemeData(
      fontFamily: 'Manrope',
      fontFamilyFallback: const ['NotoSansTamil', 'NotoSansSinhala'],
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: SoloPalette.cream,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(SoloRadius.md),
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(SoloRadius.md),
      borderSide: const BorderSide(color: SoloPalette.controlBorder),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: SoloPalette.darkForest,
        displayColor: SoloPalette.darkForest,
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: SoloPalette.cream,
        foregroundColor: SoloPalette.darkForest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),

      snackBarTheme: feedbackSnackBarTheme(scheme),
      cardTheme: CardThemeData(
        color: SoloPalette.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SoloRadius.lg),
          side: const BorderSide(color: SoloPalette.border),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: SoloPalette.forest,
          foregroundColor: SoloPalette.white,
          minimumSize: const Size(
            SoloDimensions.minimumTouchTarget,
            SoloDimensions.buttonHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: SoloSpacing.lg,
            vertical: SoloSpacing.md,
          ),
          shape: buttonShape,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: SoloPalette.forest,
          foregroundColor: SoloPalette.white,
          elevation: 0,
          minimumSize: const Size(
            SoloDimensions.minimumTouchTarget,
            SoloDimensions.buttonHeight,
          ),
          shape: buttonShape,
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: SoloPalette.forest,
          side: const BorderSide(color: SoloPalette.forest),
          minimumSize: const Size(
            SoloDimensions.minimumTouchTarget,
            SoloDimensions.buttonHeight,
          ),
          shape: buttonShape,
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: SoloPalette.forest,
          minimumSize: const Size(
            SoloDimensions.minimumTouchTarget,
            SoloDimensions.minimumTouchTarget,
          ),
          shape: buttonShape,
        ),
      ),

      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: SoloPalette.white,
        hintStyle: const TextStyle(color: SoloPalette.mutedText),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: SoloSpacing.md,
          vertical: SoloSpacing.md,
        ),
        constraints: const BoxConstraints(
          minHeight: SoloDimensions.inputHeight,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: SoloPalette.forest, width: 2),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: SoloPalette.danger),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: SoloPalette.danger, width: 2),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: SoloPalette.border,
        thickness: 1,
        space: 1,
      ),

      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: SoloPalette.white,
        indicatorColor: SoloPalette.sage,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
    );
  }

  /// Dark appearance for the Profile theme selector (PROF-J05). Surfaces and text
  /// come from the colour scheme so screens built on theme defaults stay legible.
  static ThemeData get dark {
    const background = Color(0xFF0E1814);
    const surface = Color(0xFF16231D);
    const outline = Color(0xFF2B3C33);
    const text = Color(0xFFE7F0EA);

    final scheme =
        ColorScheme.fromSeed(
          seedColor: SoloPalette.emerald,
          brightness: Brightness.dark,
        ).copyWith(
          primary: SoloPalette.lime,
          onPrimary: SoloPalette.darkForest,
          primaryContainer: const Color(0xFF1F3A2B),
          onPrimaryContainer: text,
          secondary: SoloPalette.emerald,
          surface: surface,
          onSurface: text,
          onSurfaceVariant: const Color(0xFFB4C4BA),
          outline: const Color(0xFF7D9086),
          outlineVariant: outline,
        );

    // A real dark base, so defaults ThemeData derives from brightness (icon
    // colour, chips, dialogs, canvas) are dark; only shared shapes come from light.
    final light = SoloTheme.light;
    final base =
        ThemeData(
          fontFamily: 'Manrope',
          fontFamilyFallback: const ['NotoSansTamil', 'NotoSansSinhala'],
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: background,
          visualDensity: VisualDensity.standard,
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ).copyWith(
          elevatedButtonTheme: light.elevatedButtonTheme,
          inputDecorationTheme: light.inputDecorationTheme,
        );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: ThemeData(
        fontFamily: 'Manrope',
        fontFamilyFallback: const ['NotoSansTamil', 'NotoSansSinhala'],
        brightness: Brightness.dark,
        useMaterial3: true,
      ).textTheme.apply(bodyColor: text, displayColor: text),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      snackBarTheme: feedbackSnackBarTheme(scheme),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SoloRadius.lg),
          side: const BorderSide(color: outline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: SoloPalette.lime,
          foregroundColor: SoloPalette.darkForest,
          minimumSize: const Size(
            SoloDimensions.minimumTouchTarget,
            SoloDimensions.buttonHeight,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SoloRadius.md),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: SoloPalette.lime,
          side: const BorderSide(color: SoloPalette.lime),
          minimumSize: const Size(
            SoloDimensions.minimumTouchTarget,
            SoloDimensions.buttonHeight,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SoloRadius.md),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: SoloPalette.lime),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        fillColor: surface,
        hintStyle: const TextStyle(color: Color(0xFF8FA297)),
      ),
      dividerTheme: const DividerThemeData(
        color: outline,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: Color(0xFF2F5B3F),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
    );
  }
}
