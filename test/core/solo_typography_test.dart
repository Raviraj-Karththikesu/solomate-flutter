import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/theme/solo_theme.dart';

void main() {
  test('SoloMate typography uses Manrope and multilingual fallback', () {
    for (final theme in [SoloTheme.light, SoloTheme.dark]) {
      for (final style in [theme.textTheme.bodyMedium, theme.textTheme.titleLarge,
          theme.textTheme.labelLarge, theme.primaryTextTheme.bodyMedium]) {
        expect(style?.fontFamily, 'Manrope');
        expect(style?.fontFamilyFallback, ['NotoSansTamil', 'NotoSansSinhala']);
      }
    }
  });
}
