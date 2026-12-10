import 'traveler_details_screen.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'dart:ui';

import 'package:flutter/material.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';

import '../../../../shared/widgets/api_image.dart';

import '../connect_me_controller.dart';
import '../widgets/traveler_card.dart';
import 'chat_conversation_screen.dart';
import '../../../../core/theme/solo_colors.dart';

class RequestConfirmedScreen extends StatelessWidget {
  const RequestConfirmedScreen({super.key, required this.traveler});

  final TravelerCardData traveler;

  static Color get forest => SoloColors.brand;
  static Color get cream => SoloColors.background;

  Widget confirmationIllustration() {
    return SizedBox(
      width: 280,
      height: 140,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 126,
            height: 126,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFAFBEF), Color(0xFFDDEFC8)],
              ),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: forest.withValues(alpha: 0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(left: 9, top: 31, child: _personCircle()),
                Positioned(right: 9, top: 31, child: _personCircle()),
                Positioned(
                  bottom: 9,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF79C91B), Color(0xFF08762D)],
                      ),
                      border: Border.all(color: Colors.white, width: 3),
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
          ),
          Positioned(
            left: 62,
            top: 20,
            child: _celebrationLine(const Color(0xFFF5BD23), 0.7),
          ),
          Positioned(
            left: 45,
            top: 46,
            child: _celebrationLine(const Color(0xFF69B72A), 0.3),
          ),
          Positioned(
            left: 35,
            bottom: 40,
            child: _celebrationLine(const Color(0xFFF5BD23), -0.4),
          ),
          Positioned(
            left: 58,
            bottom: 15,
            child: _celebrationLine(const Color(0xFF159447), -0.7),
          ),
          Positioned(
            right: 62,
            top: 20,
            child: _celebrationLine(const Color(0xFF69B72A), -0.7),
          ),
          Positioned(
            right: 43,
            top: 44,
            child: _celebrationLine(const Color(0xFFF5BD23), -0.4),
          ),
          Positioned(
            right: 35,
            bottom: 40,
            child: _celebrationLine(const Color(0xFFF5BD23), 0.4),
          ),
          Positioned(
            right: 59,
            bottom: 15,
            child: _celebrationLine(const Color(0xFF159447), 0.7),
          ),
        ],
      ),
    );
  }

  Widget _personCircle() {
    return Container(
      width: 57,
      height: 57,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFEAF3D9),
        border: Border.all(color: const Color(0xFF126322), width: 1.8),
      ),
      child: const Icon(
        Icons.person_rounded,
        color: Color(0xFF126322),
        size: 45,
      ),
    );
  }

  Widget _celebrationLine(Color color, double angle) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: 11,
        height: 3.5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  String get countryFlag {
    final country = traveler.subtitle.toLowerCase();

    if (country.contains('sri lanka')) return '\u{1F1F1}\u{1F1F0}';
    if (country.contains('india')) return '\u{1F1EE}\u{1F1F3}';
    if (country.contains('united kingdom')) return '\u{1F1EC}\u{1F1E7}';
    if (country.contains('australia')) return '\u{1F1E6}\u{1F1FA}';
    if (country.contains('usa')) return '\u{1F1FA}\u{1F1F8}';

    return '\u{1F30D}';
  }

  Widget travelerProfileCard() {
    final photo = traveler.photoUrl;

    final ImageProvider? image = photo == null || photo.isEmpty
        ? null
        : photo.startsWith('assets/')
        ? AssetImage(photo)
        : apiImage(photo);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: SoloColors.surface,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFE8E9DF)),
        boxShadow: [
          BoxShadow(
            color: forest.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final profile = Row(
            children: [
              Stack(
                children: [
                  ProfilePhotoAvatar(
                    travelerId: traveler.id,
                    radius: 34,
                    backgroundColor: const Color(0xFFE8F3E7),
                    foregroundImage: image,
                    onForegroundImageError: image == null ? null : (_, _) {},
                    child: Icon(
                      Icons.person_rounded,
                      color: forest,
                      size: 35,
                    ),
                  ),
                  if (traveler.isOnline)
                    Positioned(
                      right: 0,
                      bottom: 1,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: const Color(0xFF36BC19),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 9),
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
                              color: forest,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (traveler.isVerified)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(
                              Icons.verified,
                              color: Color(0xFF1685ED),
                              size: 18,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$countryFlag ${traveler.subtitle}',
                      style: const TextStyle(
                        color: Color(0xFF34483A),
                        fontSize: 13,
                      ),
                    ),
                    if (traveler.rating != null) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFF5A623),
                            size: 20,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              '${traveler.rating!.toStringAsFixed(1)}'
                              '${traveler.reviewCount == null ? '' : ' (${traveler.reviewCount})'}',
                              style: TextStyle(
                                color: forest,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );

          final tripLabel = traveler.tripLabel;

          if (tripLabel == null || tripLabel.trim().isEmpty) {
            return profile;
          }

          final trip = Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F3D5),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  color: Color(0xFF159447),
                  size: 24,
                ),
                const SizedBox(height: 4),
                Text(
                  tripLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: forest,
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          );

          if (constraints.maxWidth < 280 ||
              MediaQuery.textScalerOf(context).scale(14) > 18) {
            return Column(
              children: [
                profile,
                const SizedBox(height: 8),
                SizedBox(width: double.infinity, child: trip),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: profile),
              const SizedBox(width: 8),
              SizedBox(width: 90, child: trip),
            ],
          );
        },
      ),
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
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 1.8, sigmaY: 1.8),
              child: Image.asset(
                'assets/images/connect_me/traveler_details_banner.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 5,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 21,
                        backgroundColor: forest.withValues(alpha: 0.55),
                        child: IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(width: 42),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 79),
                          padding: const EdgeInsets.fromLTRB(14, 67, 14, 12),
                          decoration: BoxDecoration(
                            color: cream,
                            borderRadius: BorderRadius.circular(29),
                            boxShadow: [
                              BoxShadow(
                                color: forest.withValues(alpha: 0.12),
                                blurRadius: 18,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              AppText(
                                'Request Confirmed!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 29,
                                  fontWeight: FontWeight.w800,
                                  color: forest,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: traveler.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const TextSpan(
                                      text:
                                          ' accepted your connection request. '
                                          'You can now start chatting and plan your trip together.',
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.35,
                                  color: Color(0xFF34434A),
                                ),
                              ),
                              const SizedBox(height: 12),
                              travelerProfileCard(),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: SoloColors.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFE8E9DF),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Expanded(
                                      child: _ConnectionStage(
                                        icon: Icons.check_rounded,
                                        label: 'Request Sent',
                                      ),
                                    ),
                                    Expanded(
                                      child: _ConnectionStage(
                                        icon: Icons.check_rounded,
                                        label: 'Accepted',
                                      ),
                                    ),
                                    Expanded(
                                      child: _ConnectionStage(
                                        icon: Icons.chat_bubble_rounded,
                                        label: 'Chat Ready',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: SoloColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(17),
                                  border: Border.all(
                                    color: const Color(0xFFD8E9D4),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 21,
                                      backgroundColor: Color(0xFFD7EACB),
                                      child: Icon(
                                        Icons.info_outline_rounded,
                                        color: SoloColors.brand,
                                        size: 25,
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "You're ready to connect!",
                                            style: TextStyle(
                                              color: forest,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          SizedBox(height: 3),
                                          Text(
                                            'You are now connected. Start a conversation to coordinate your trip.',
                                            style: TextStyle(
                                              color: Color(0xFF34483A),
                                              fontSize: 13,
                                              height: 1.35,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      Color(0xFF389500),
                                      Color(0xFF08732B),
                                      Color(0xFF004421),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    BoxShadow(
                                      color: forest.withValues(alpha: 0.20),
                                      blurRadius: 9,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: FilledButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).push<void>(
                                      connectMeRoute<void>(
                                        context,
                                        (_) => ChatConversationScreen(
                                          traveler: traveler,
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const _ReferenceChatIcon(
                                    color: Colors.white,
                                    size: 27,
                                  ),
                                  label: const AppText('Start Chat'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    shadowColor: Colors.transparent,
                                    minimumSize: const Size(0, 50),
                                    shape: const StadiumBorder(),
                                    textStyle: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 9),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).push<void>(
                                      connectMeRoute<void>(
                                        context,
                                        (_) => TravelerDetailsScreen(
                                          traveler: traveler,
                                          isConnected: true,
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.people_outline_rounded,
                                    size: 24,
                                  ),
                                  label: const AppText('View Connection'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: forest,
                                    backgroundColor: cream,
                                    minimumSize: const Size(0, 48),
                                    side: const BorderSide(
                                      color: Color(0xFF159447),
                                      width: 1.5,
                                    ),
                                    shape: const StadiumBorder(),
                                    textStyle: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              TextButton.icon(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 19,
                                ),
                                label: const AppText('Back to Connect Me'),
                                style: TextButton.styleFrom(
                                  foregroundColor: forest,
                                  minimumSize: const Size(0, 44),
                                  textStyle: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        confirmationIllustration(),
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

class _ConnectionStage extends StatelessWidget {
  const _ConnectionStage({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isFirst = label == 'Request Sent';
    final isReady = label == 'Chat Ready';

    const green = Color(0xFF159447);
    const grey = Color(0xFFB5B8B3);

    return Column(
      children: [
        SizedBox(
          height: 43,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 2,
                      color: isFirst
                          ? Colors.transparent
                          : isReady
                          ? grey
                          : green,
                    ),
                  ),
                  const SizedBox(width: 28),
                  Expanded(
                    child: Container(
                      height: 2,
                      color: isReady
                          ? Colors.transparent
                          : isFirst
                          ? green
                          : grey,
                    ),
                  ),
                ],
              ),
              Container(
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isReady ? Colors.white : null,
                  border: isReady ? Border.all(color: grey, width: 1.6) : null,
                  gradient: isReady
                      ? null
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF36B900), Color(0xFF08732B)],
                        ),
                ),
                child: Center(
                  child: isReady
                      ? const _ReferenceChatIcon(
                          color: Color(0xFF777E78),
                          size: 24,
                        )
                      : Icon(icon, color: Colors.white, size: 25),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isReady ? const Color(0xFF343434) : SoloColors.brand,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ReferenceChatIcon extends StatelessWidget {
  const _ReferenceChatIcon({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ReferenceChatPainter(color),
    );
  }
}

class _ReferenceChatPainter extends CustomPainter {
  const _ReferenceChatPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);

    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bubble = Path()
      ..moveTo(16, 3)
      ..cubicTo(33, 3, 33, 26, 16, 26)
      ..lineTo(12, 26)
      ..lineTo(5, 30)
      ..lineTo(6, 23)
      ..cubicTo(-3, 15, 3, 3, 16, 3)
      ..close();

    canvas.drawPath(bubble, outline);

    final dot = Paint()..color = color;

    for (final x in [10.0, 16.0, 22.0]) {
      canvas.drawCircle(Offset(x, 14.5), 1.6, dot);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ReferenceChatPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
