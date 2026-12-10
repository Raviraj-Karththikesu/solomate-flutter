import 'dart:ui';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';

import '../../../../shared/widgets/api_image.dart';

import '../connect_me_controller.dart';
import '../widgets/traveler_card.dart';
import '../../../../core/theme/solo_colors.dart';

class RequestSentScreen extends StatelessWidget {
  const RequestSentScreen({super.key, required this.traveler});

  final TravelerCardData traveler;

  static Color get forest => SoloColors.brand;
  static Color get cream => SoloColors.background;
  static const green = Color(0xFF159447);
  static Color get sage => SoloColors.surfaceMuted;

  ImageProvider? get _photo {
    final photo = traveler.photoUrl;

    if (photo == null || photo.isEmpty) return null;

    return photo.startsWith('assets/') ? AssetImage(photo) : apiImage(photo);
  }

  String get _flag {
    final country = traveler.subtitle.toLowerCase();

    if (country.contains('sri lanka')) return '🇱🇰';
    if (country.contains('india')) return '🇮🇳';

    return '';
  }

  BoxDecoration _cardDecoration({
    Color? color,
    double radius = 20,
  }) {
    return BoxDecoration(
      color: color ?? SoloColors.background,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: const Color(0xFFE7E8DF)),
      boxShadow: [
        BoxShadow(
          color: forest.withValues(alpha: 0.08),
          blurRadius: 12,
          offset: const Offset(0, 5),
        ),
      ],
    );
  }

  Widget _successIllustration() {
    return SizedBox(
      width: 184,
      height: 158,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 136,
            height: 136,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFE5F1CC)],
              ),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: forest.withValues(alpha: 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Center(
              child: SizedBox(
                width: 100,
                height: 100,
                child: CustomPaint(painter: _FoldedPlanePainter()),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _FlightPathPainter()),
            ),
          ),
          Positioned(
            right: 17,
            bottom: 10,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF078B24), Color(0xFF65C624)],
                ),
                border: Border.all(color: Colors.white, width: 2.5),
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 27,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileCard() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ProfilePhotoAvatar(
                travelerId: traveler.id,
                radius: 36,
                backgroundColor: sage,
                foregroundImage: _photo,
                onForegroundImageError: _photo == null ? null : (_, _) {},
                child: Icon(
                  Icons.person_outline,
                  color: forest,
                  size: 30,
                ),
              ),
              if (traveler.isOnline)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: green,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        traveler.name,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: forest,
                        ),
                      ),
                    ),
                    if (traveler.isVerified) ...[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.verified,
                        color: Color(0xFF1685ED),
                        size: 17,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$_flag ${traveler.subtitle}'.trim(),
                  style: TextStyle(
                    fontSize: 14,
                    color: forest,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (traveler.rating != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFF5A623),
                        size: 19,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${traveler.rating!.toStringAsFixed(1)}'
                          '${traveler.reviewCount == null ? '' : ' (${traveler.reviewCount})'}',
                          style: TextStyle(
                            fontSize: 14,
                            color: forest,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (traveler.tripLabel != null && traveler.tripLabel!.isNotEmpty) ...[
            const SizedBox(width: 6),
            Container(
              width: 94,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5D4),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    color: green,
                    size: 23,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    traveler.tripLabel!.replaceFirst(' - ', '\n'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: forest,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stage(IconData icon, String label, {bool completed = false}) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: completed ? green : cream,
              shape: BoxShape.circle,
              border: Border.all(
                color: completed ? green : const Color(0xFFB8C5B9),
                width: 1.5,
              ),
            ),
            child: Icon(
              icon,
              size: 20,
              color: completed ? Colors.white : const Color(0xFF66776A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: completed ? forest : const Color(0xFF46574B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: _cardDecoration(),
      child: Stack(
        children: [
          Positioned(
            top: 19,
            left: 42,
            right: 42,
            child: Container(
              height: 2,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [green, Color(0xFFCCD6CA), Color(0xFFCCD6CA)],
                ),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _stage(Icons.send_rounded, 'Request Sent', completed: true),
              _stage(Icons.schedule_rounded, 'Pending\nResponse'),
              _stage(Icons.groups_outlined, 'Connected'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _notificationCard({bool live = false}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: sage,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: forest, size: 27),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              live
                  ? 'Your request is pending. You can cancel it any time; '
                        'once they accept, you can chat.'
                  : 'Preview only: your request is pending. '
                        'Response notifications are not active yet.',
              style: TextStyle(
                color: forest,
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buttons(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(
              Icons.close_rounded,
              color: Color(0xFFD32F2F),
              size: 24,
            ),
            label: const AppText('Cancel Request'),
            style: OutlinedButton.styleFrom(
              foregroundColor: forest,
              backgroundColor: SoloColors.surface,
              minimumSize: const Size(0, 52),
              side: const BorderSide(color: Color(0xFFD9E2D5)),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: forest,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 52),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Back to Traveler Details'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 300,
            child: ClipRect(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                child: Image.asset(
                  'assets/images/connect_me/traveler_details_banner.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 300,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    cream.withValues(alpha: 0.85),
                    Colors.transparent,
                    cream,
                  ],
                  stops: const [0, 0.42, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 5, 16, 0),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: forest.withValues(alpha: 0.48),
                      child: IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 5, 12, 10),
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 88),
                          padding: const EdgeInsets.fromLTRB(14, 78, 14, 20),
                          decoration: _cardDecoration(color: cream, radius: 28),
                          child: Column(
                            children: [
                              AppText(
                                'Connection Request Sent!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 25,
                                  height: 1.15,
                                  color: forest,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(
                                      text: 'Your request to connect with ',
                                    ),
                                    TextSpan(
                                      text: traveler.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    TextSpan(
                                      text:
                                          ConnectMeScope.maybeOf(context) ==
                                              null
                                          ? ' is pending in this preview.'
                                          : ' is waiting for their answer.',
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: forest,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 15),
                              _profileCard(),
                              const SizedBox(height: 12),
                              _progressCard(),
                              const SizedBox(height: 12),
                              _notificationCard(
                                live: ConnectMeScope.maybeOf(context) != null,
                              ),
                              const SizedBox(height: 14),
                              _buttons(context),
                            ],
                          ),
                        ),
                        _successIllustration(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FoldedPlanePainter extends CustomPainter {
  const _FoldedPlanePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    void drawWing(List<Offset> points, Color color) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);

      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }

      path.close();
      canvas.drawPath(path, Paint()..color = color);
    }

    drawWing(const [
      Offset(8, 43),
      Offset(94, 8),
      Offset(69, 91),
      Offset(45, 66),
    ], const Color(0xFF159447));

    drawWing(const [
      Offset(8, 43),
      Offset(94, 8),
      Offset(31, 53),
    ], const Color(0xFF42AA43));

    drawWing(const [
      Offset(31, 53),
      Offset(94, 8),
      Offset(45, 66),
      Offset(37, 84),
    ], const Color(0xFF00552C));

    drawWing(const [
      Offset(45, 66),
      Offset(37, 84),
      Offset(57, 75),
    ], const Color(0xFF91CF70));

    drawWing(const [
      Offset(31, 53),
      Offset(83, 19),
      Offset(45, 66),
    ], const Color(0xFFF8FFF2));

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FoldedPlanePainter oldDelegate) => false;
}

class _FlightPathPainter extends CustomPainter {
  const _FlightPathPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 184, size.height / 158);

    final line = Paint()
      ..color = const Color(0xFF07552D)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final flightPath = Path()
      ..moveTo(5, 145)
      ..cubicTo(7, 123, 29, 113, 40, 121)
      ..cubicTo(55, 132, 64, 103, 48, 105)
      ..cubicTo(29, 109, 43, 139, 62, 132)
      ..quadraticBezierTo(73, 129, 80, 115);

    for (final metric in flightPath.computeMetrics()) {
      for (double i = 0; i < metric.length; i += 7) {
        final end = i + 4 > metric.length ? metric.length : i + 4;

        canvas.drawPath(metric.extractPath(i, end), line);
      }
    }

    void celebrate(Color color, Offset start, Offset end) {
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = color
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }

    // Orange
    celebrate(
      const Color(0xFFF5A623),
      const Offset(7, 57),
      const Offset(15, 61),
    );

    celebrate(
      const Color(0xFFF5A623),
      const Offset(168, 56),
      const Offset(177, 51),
    );

    // Green
    celebrate(
      const Color(0xFF83C934),
      const Offset(10, 91),
      const Offset(18, 88),
    );

    celebrate(
      const Color(0xFF83C934),
      const Offset(168, 92),
      const Offset(178, 96),
    );

    // Sky blue
    celebrate(
      const Color(0xFF25A7C4),
      const Offset(19, 28),
      const Offset(25, 34),
    );

    celebrate(
      const Color(0xFF25A7C4),
      const Offset(159, 31),
      const Offset(165, 24),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FlightPathPainter oldDelegate) => false;
}
