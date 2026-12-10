import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:ui';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';

import '../../../../shared/widgets/api_image.dart';

import '../connect_me_controller.dart';
import '../widgets/traveler_card.dart';
import 'request_confirmed_screen.dart';
import '../../../../core/theme/solo_colors.dart';

class RequestReceivedScreen extends StatelessWidget {
  const RequestReceivedScreen({super.key, required this.traveler});

  final TravelerCardData traveler;

  static Color get forest => SoloColors.brand;
  static Color get cream => SoloColors.background;
  static const green = Color(0xFF159447);
  static Color get sage => SoloColors.surfaceMuted;

  ImageProvider? get travelerPhoto {
    final photo = traveler.photoUrl;
    if (photo == null || photo.isEmpty) return null;

    if (photo.startsWith('assets/')) {
      return AssetImage(photo);
    }

    return apiImage(photo);
  }

  String get countryFlag {
    final country = traveler.subtitle.toLowerCase();

    if (country.contains('sri lanka')) return '🇱🇰';
    if (country.contains('india')) return '🇮🇳';
    if (country.contains('united kingdom')) return '🇬🇧';
    if (country.contains('australia')) return '🇦🇺';
    if (country.contains('usa')) return '🇺🇸';

    return '🌍';
  }

  IconData interestIcon(String interest) {
    final value = interest.toLowerCase();

    if (value.contains('photo')) return Icons.camera_alt_outlined;
    if (value.contains('hik') || value.contains('trek')) {
      return Icons.hiking;
    }
    if (value.contains('mountain')) return Icons.terrain;
    if (value.contains('food')) return Icons.restaurant_outlined;
    if (value.contains('beach')) return Icons.beach_access_outlined;
    if (value.contains('cycle')) return Icons.directions_bike;
    if (value.contains('nature')) return Icons.eco_outlined;
    if (value.contains('culture')) return Icons.account_balance_outlined;

    return Icons.explore_outlined;
  }

  Widget sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: green, size: 23),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: forest,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  BoxDecoration get cardDecoration => BoxDecoration(
    color: SoloColors.surface,
    borderRadius: BorderRadius.circular(21),
    border: Border.all(color: const Color(0xFFE8E9DF)),
    boxShadow: [
      BoxShadow(
        color: forest.withValues(alpha: 0.08),
        blurRadius: 13,
        offset: const Offset(0, 5),
      ),
    ],
  );

  Widget profileIllustration() {
    return SizedBox(
      height: 116,
      width: 280,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 17,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: SoloColors.surface,
                shape: BoxShape.circle,
              ),
              // The signed-in traveler (you). No stock photo of a stranger.
              child: CircleAvatar(
                radius: 48,
                backgroundColor: sage,
                child: Icon(Icons.person_rounded, color: forest, size: 52),
              ),
            ),
          ),
          Positioned(
            right: 17,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: SoloColors.surface,
                shape: BoxShape.circle,
              ),
              child: ProfilePhotoAvatar(
                travelerId: traveler.id,
                radius: 48,
                backgroundColor: sage,
                foregroundImage: travelerPhoto,
                onForegroundImageError: travelerPhoto == null
                    ? null
                    : (_, _) {},
                child: Icon(
                  Icons.person_rounded,
                  color: forest,
                  size: 52,
                ),
              ),
            ),
          ),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF65B919),
                  Color(0xFF159447),
                  SoloColors.brand,
                ],
              ),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: [
                BoxShadow(color: forest.withValues(alpha: 0.2), blurRadius: 9),
              ],
            ),
            child: const SizedBox(
              width: 36,
              height: 36,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: 0,
                    child: Icon(
                      Icons.groups_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 9,
                      backgroundColor: Color(0xFF287F0B),
                      child: Icon(
                        Icons.check_circle,
                        color: Colors.white,
                        size: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 4,
            top: 17,
            child: _decorationDot(const Color(0xFFF5A623)),
          ),
          Positioned(
            right: 5,
            top: 22,
            child: _decorationDot(const Color(0xFF25A7C4)),
          ),
          Positioned(
            left: 10,
            bottom: 9,
            child: _decorationDot(const Color(0xFF83C934)),
          ),
          Positioned(
            right: 10,
            bottom: 9,
            child: _decorationDot(const Color(0xFFF5A623)),
          ),
        ],
      ),
    );
  }

  Widget _decorationDot(Color color) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget travelerDetails() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: cardDecoration,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final profile = Row(
            children: [
              Stack(
                children: [
                  ProfilePhotoAvatar(
                    travelerId: traveler.id,
                    radius: 32,
                    backgroundColor: sage,
                    foregroundImage: travelerPhoto,
                    onForegroundImageError: travelerPhoto == null
                        ? null
                        : (_, _) {},
                    child: const Icon(Icons.person_outline),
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
              const SizedBox(width: 8),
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
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (traveler.isVerified)
                          const Padding(
                            padding: EdgeInsets.only(left: 3),
                            child: Icon(
                              Icons.verified,
                              color: Color(0xFF1685ED),
                              size: 16,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$countryFlag ${traveler.subtitle}',
                      style: TextStyle(color: forest, fontSize: 12),
                    ),
                    if (traveler.rating != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFF5A623),
                            size: 17,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              '${traveler.rating!.toStringAsFixed(1)}'
                              '${traveler.reviewCount == null ? '' : ' (${traveler.reviewCount})'}',
                              style: TextStyle(
                                color: forest,
                                fontSize: 12,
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

          if (traveler.tripLabel == null || traveler.tripLabel!.isEmpty) {
            return profile;
          }

          final trip = Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F3D5),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  color: green,
                  size: 21,
                ),
                const SizedBox(height: 4),
                Text(
                  traveler.tripLabel!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: forest,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (traveler.tripMatchPercentage != null)
                  Text(
                    '${traveler.tripMatchPercentage}% match',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: forest,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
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
              const SizedBox(width: 7),
              SizedBox(width: 92, child: trip),
            ],
          );
        },
      ),
    );
  }

  Widget biographyCard() {
    final biography = traveler.biography;

    if (biography == null || biography.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF4EF),
        borderRadius: BorderRadius.circular(19),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.format_quote_rounded, color: green, size: 28),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              biography,
              style: const TextStyle(
                color: Color(0xFF34483A),
                fontSize: 14,
                height: 1.5,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget interestsSection() {
    if (traveler.interests.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 8,
      runSpacing: 9,
      children: traveler.interests.map((interest) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: sage,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(interestIcon(interest), color: forest, size: 19),
              const SizedBox(width: 7),
              Text(
                interest,
                style: TextStyle(
                  color: forest,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget actionButtons(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF4A9F08), Color(0xFF08752D), SoloColors.brand],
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
            onPressed: () async {
              final live = ConnectMeScope.maybeOf(context);
              final id = traveler.id;
              if (live != null && id != null) {
                try {
                  await live.accept(id);
                } on Object catch (error) {
                  if (context.mounted) {
                    SoloNotice.of(context).show(
                      NoticeMessage(kind: NoticeKind.error, 
                        content: Text(ConnectMeController.explain(error)),
                      ),
                    );
                  }
                  return;
                }
              }
              if (!context.mounted) return;
              Navigator.of(context).pushReplacement<void, bool>(
                connectMeRoute<void>(
                  context,
                  (_) => RequestConfirmedScreen(traveler: traveler),
                ),
                result: true,
              );
            },
            icon: const Icon(Icons.check_rounded, size: 25),
            label: const AppText('Accept Request'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              shadowColor: Colors.transparent,
              minimumSize: const Size(0, 50),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () async {
              final live = ConnectMeScope.maybeOf(context);
              final id = traveler.id;
              if (live != null && id != null) {
                try {
                  await live.decline(id);
                } on Object catch (error) {
                  if (context.mounted) {
                    SoloNotice.of(context).show(
                      NoticeMessage(kind: NoticeKind.error, 
                        content: Text(ConnectMeController.explain(error)),
                      ),
                    );
                  }
                  return;
                }
              }
              if (context.mounted) Navigator.of(context).pop(false);
            },
            icon: const Icon(
              Icons.close_rounded,
              color: Color(0xFFD32F2F),
              size: 25,
            ),
            label: const AppText('Decline'),
            style: OutlinedButton.styleFrom(
              backgroundColor: cream,
              foregroundColor: forest,
              minimumSize: const Size(0, 49),
              side: const BorderSide(color: Color(0xFF159447), width: 1.5),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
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
            height: 310,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 1.8, sigmaY: 1.8),
              child: Image.asset(
                'assets/images/connect_me/traveler_details_banner.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [
                    cream.withValues(alpha: 0.16),
                    cream.withValues(alpha: 0.30),
                    cream,
                  ],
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
                    padding: const EdgeInsets.only(left: 17, top: 7),
                    child: CircleAvatar(
                      radius: 22,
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
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(13, 0, 13, 18),
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 72),
                          padding: const EdgeInsets.fromLTRB(13, 55, 13, 14),
                          decoration: BoxDecoration(
                            color: cream,
                            borderRadius: BorderRadius.circular(29),
                            border: Border.all(color: const Color(0xFFE9E6DC)),
                            boxShadow: [
                              BoxShadow(
                                color: forest.withValues(alpha: 0.12),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: AppText(
                                  'Connection Request Received!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: forest,
                                    fontSize: 23,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 9),
                              Center(
                                child: Text(
                                  '${traveler.name} wants to connect with you.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF46574B),
                                    fontSize: 14,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              travelerDetails(),
                              const SizedBox(height: 10),
                              sectionTitle(
                                'About ${traveler.name.split(' ').first}',
                                Icons.person_outline_rounded,
                              ),
                              const SizedBox(height: 7),
                              biographyCard(),
                              if (traveler.interests.isNotEmpty) ...[
                                const SizedBox(height: 9),
                                sectionTitle(
                                  'Travel Interests',
                                  Icons.favorite_border_rounded,
                                ),
                                const SizedBox(height: 7),
                                interestsSection(),
                              ],

                              const SizedBox(height: 14),
                              actionButtons(context),
                            ],
                          ),
                        ),
                        profileIllustration(),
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
