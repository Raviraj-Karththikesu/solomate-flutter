import 'package:flutter/material.dart';

import '../../../../core/theme/solo_palette.dart';
import '../../../../core/theme/solo_tokens.dart';
import '../../../../core/theme/solo_colors.dart';

/// Premium landscape illustration; no third-party media call or unapproved asset.
final class HomeJourneyHero extends StatelessWidget {
  const HomeJourneyHero({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(SoloRadius.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 232),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                SoloPalette.darkForest,
                SoloColors.brand,
                SoloPalette.emerald,
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.loose,
            children: [
              const Positioned.fill(
                child: CustomPaint(painter: _MountainLandscapePainter()),
              ),
              Padding(
                padding: const EdgeInsets.all(SoloSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: SoloSpacing.md,
                        vertical: SoloSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: SoloPalette.lime.withValues(alpha: 0.50),
                        ),
                        color: SoloPalette.darkForest.withValues(alpha: 0.36),
                        borderRadius: BorderRadius.circular(SoloRadius.pill),
                      ),
                      child: const Text(
                        'DISCOVER SRI LANKA',
                        style: TextStyle(
                          color: SoloPalette.lime,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.7,
                        ),
                      ),
                    ),
                    const SizedBox(height: SoloSpacing.lg),
                    const Text(
                      'Every journey\nbegins with you.',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        height: 1.10,
                        letterSpacing: -0.6,
                        color: SoloPalette.white,
                      ),
                    ),
                    const SizedBox(height: SoloSpacing.lg),
                    Text(
                      'Travel freely. Discover thoughtfully.',
                      style: TextStyle(
                        color: SoloPalette.white.withValues(alpha: 0.86),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _MountainLandscapePainter extends CustomPainter {
  const _MountainLandscapePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sun = Paint()..color = SoloPalette.lime.withValues(alpha: 0.36);
    canvas.drawCircle(Offset(size.width * .85, size.height * .29), 39, sun);
    canvas.drawCircle(
      Offset(size.width * .85, size.height * .29),
      57,
      Paint()..color = SoloPalette.lime.withValues(alpha: 0.065),
    );

    final far = Path()
      ..moveTo(0, size.height * .82)
      ..lineTo(size.width * .18, size.height * .60)
      ..lineTo(size.width * .40, size.height * .82)
      ..lineTo(size.width * .63, size.height * .49)
      ..lineTo(size.width, size.height * .79)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      far,
      Paint()..color = SoloColors.surfaceMuted.withValues(alpha: 0.10),
    );

    final near = Path()
      ..moveTo(0, size.height * .97)
      ..lineTo(size.width * .20, size.height * .77)
      ..lineTo(size.width * .41, size.height * .90)
      ..lineTo(size.width * .71, size.height * .66)
      ..lineTo(size.width, size.height * .90)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      near,
      Paint()..color = SoloPalette.darkForest.withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
