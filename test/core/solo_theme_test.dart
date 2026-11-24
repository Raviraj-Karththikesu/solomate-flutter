import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/theme/solo_palette.dart';
import 'package:solomate_flutter/core/theme/solo_theme.dart';
import 'package:solomate_flutter/core/theme/solo_tokens.dart';

double contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();

  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;

  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('uses Material 3 and light brightness', () {
    final theme = SoloTheme.light;

    expect(theme.useMaterial3, isTrue);
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, SoloPalette.forest);
  });

  test('preserves premium cream and white surfaces', () {
    final theme = SoloTheme.light;

    expect(theme.scaffoldBackgroundColor, SoloPalette.cream);

    expect(theme.colorScheme.surface, SoloPalette.white);
  });

  test('primary and accent text meet WCAG AA contrast', () {
    expect(
      contrastRatio(SoloPalette.white, SoloPalette.forest),
      greaterThanOrEqualTo(4.5),
    );

    expect(
      contrastRatio(SoloPalette.darkForest, SoloPalette.lime),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('body and muted text meet WCAG AA contrast', () {
    for (final background in [SoloPalette.white, SoloPalette.cream]) {
      expect(
        contrastRatio(SoloPalette.darkForest, background),
        greaterThanOrEqualTo(4.5),
      );

      expect(
        contrastRatio(SoloPalette.mutedText, background),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('semantic text meets required contrast', () {
    final pairs = [
      (SoloPalette.success, SoloPalette.successSurface),
      (SoloPalette.warning, SoloPalette.warningSurface),
      (SoloPalette.danger, SoloPalette.dangerSurface),
      (SoloPalette.information, SoloPalette.informationSurface),
    ];

    for (final pair in pairs) {
      expect(contrastRatio(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
    }
  });

  test('interactive control borders meet contrast', () {
    for (final background in [SoloPalette.white, SoloPalette.cream]) {
      expect(
        contrastRatio(SoloPalette.controlBorder, background),
        greaterThanOrEqualTo(3),
      );
    }
  });

  test('spacing and button dimensions are consistent', () {
    expect(SoloSpacing.md, 16);
    expect(SoloSpacing.lg, 24);

    expect(SoloDimensions.minimumTouchTarget, greaterThanOrEqualTo(48));

    final minimumSize = SoloTheme.light.filledButtonTheme.style!.minimumSize!
        .resolve({})!;

    expect(minimumSize.height, greaterThanOrEqualTo(48));
    expect(minimumSize.width, greaterThanOrEqualTo(48));
  });

  testWidgets('common themed controls render successfully', (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: SoloTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              const TextField(decoration: InputDecoration(labelText: 'Input')),
              const Card(child: Text('Card')),
              FilledButton(
                onPressed: () => tapped = true,
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(Card), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });
}
