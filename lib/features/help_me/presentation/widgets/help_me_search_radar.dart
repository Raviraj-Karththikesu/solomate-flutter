import 'dart:math' as math;

import 'package:flutter/material.dart';

class HelpMeSearchRadar extends StatefulWidget {
  const HelpMeSearchRadar({super.key});

  @override
  State<HelpMeSearchRadar> createState() => _HelpMeSearchRadarState();
}

class _HelpMeSearchRadarState extends State<HelpMeSearchRadar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Nearby helper search animation',
      child: SizedBox(
        width: double.infinity,
        height: 136,
        child: Center(
          child: AspectRatio(
            aspectRatio: 1,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RadarPainter(_controller.value),
                      ),
                    ),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFF00B96A), Color(0xFF006B42)],
                        ),
                        boxShadow: [
                          BoxShadow(color: Color(0x44006B42), blurRadius: 18),
                        ],
                      ),
                      child: const Icon(
                        Icons.handshake_outlined,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * .46;

    const colors = [
      Color(0xFFDFF5E9),
      Color(0xFFB7E8D1),
      Color(0xFF83D7B2),
      Color(0xFF43BE8C),
    ];

    for (var i = 0; i < colors.length; i++) {
      final ringRadius = radius * (1 - i * .20);

      canvas.drawCircle(center, ringRadius, Paint()..color = colors[i]);

      canvas.drawCircle(
        center,
        ringRadius,
        Paint()
          ..color = Colors.white.withValues(alpha: .65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    final angle = progress * math.pi * 2;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);

    canvas.drawArc(
      bounds,
      0,
      math.pi / 3,
      true,
      Paint()
        ..shader = const SweepGradient(
          startAngle: 0,
          endAngle: math.pi / 3,
          colors: [Color(0x0000FF80), Color(0x9900FF80)],
        ).createShader(bounds),
    );

    canvas.drawLine(
      Offset.zero,
      Offset(radius * math.cos(math.pi / 3), radius * math.sin(math.pi / 3)),
      Paint()
        ..color = const Color(0xFF7AFFB2)
        ..strokeWidth = 2,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
