import 'package:flutter/material.dart';

import 'solo_palette.dart';
import 'solo_tokens.dart';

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
}
