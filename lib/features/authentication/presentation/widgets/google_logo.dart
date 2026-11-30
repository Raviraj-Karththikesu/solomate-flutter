import 'package:flutter/material.dart';

/// Shared decorative Google mark.
/// Google sign-in remains disabled.
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: const GoogleLogoPainter()),
    );
  }
}

class GoogleLogoPainter extends CustomPainter {
  const GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.36;
    final stroke = size.width * 0.22;

    const red = Color(0xFFEA4335);
    const yellow = Color(0xFFFBBC05);
    const green = Color(0xFF34A853);
    const blue = Color(0xFF4285F4);

    final arcs = [
      (red, -2.47, 1.35),
      (yellow, -3.55, 1.08),
      (green, 2.75, 1.12),
      (blue, -0.28, 1.32),
    ];

    for (final (color, start, sweep) in arcs) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        Paint()
          ..color = color
          ..strokeWidth = stroke
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.butt,
      );
    }

    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.49,
        size.height * 0.45,
        size.width * 0.44,
        size.height * 0.20,
      ),
      Paint()..color = blue,
    );
  }

  @override
  bool shouldRepaint(covariant GoogleLogoPainter oldDelegate) => false;
}
