import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import '../../../../shared/widgets/profile_photo_avatar.dart';
import '../../../../core/theme/solo_colors.dart';

import '../../../../shared/widgets/api_image.dart';

class TravelerCard extends StatelessWidget {
  const TravelerCard({
    super.key,
    required this.name,
    required this.subtitle,
    required this.interests,
    required this.onView,
    this.photoUrl,
    this.travelerId,
    this.isVerified = false,
    this.rating,
    this.reviewCount,
    this.tripLabel,
  });

  final String name;
  final String subtitle;
  final List<String> interests;
  final String? photoUrl;
  final String? travelerId;
  final bool isVerified;
  final double? rating;
  final int? reviewCount;
  final String? tripLabel;
  final VoidCallback onView;

  IconData _interestIcon(String interest) {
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

  @override
  Widget build(BuildContext context) {
    final green = SoloColors.brand;
    final dark = SoloColors.brand;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: SoloColors.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDE8DD)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF463D2B).withValues(alpha: 0.09),
            blurRadius: 13,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 350;
          final narrow = constraints.maxWidth < 290;

          final photo = ProfilePhotoAvatar(
            travelerId: travelerId,
            radius: narrow ? 24 : (compact ? 27 : 30),
            backgroundColor: const Color(0xFFE8F2E5),
            previewImage: photoUrl == null || photoUrl!.isEmpty
                ? null
                : photoUrl!.startsWith('assets/')
                ? AssetImage(photoUrl!) as ImageProvider
                : apiImage(photoUrl!),
            child: Icon(Icons.person_outline, color: dark, size: 28),
          );

          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF18241E),
                      ),
                    ),
                  ),
                  if (isVerified) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified,
                      color: Color(0xFF1685ED),
                      size: 16,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  if (subtitle.toLowerCase().contains('sri lanka'))
                    const Text(
                      '\u{1F1F1}\u{1F1F0}',
                      style: TextStyle(fontSize: 14),
                    )
                  else if (subtitle.toLowerCase().contains('india'))
                    const Text(
                      '\u{1F1EE}\u{1F1F3}',
                      style: TextStyle(fontSize: 14),
                    )
                  else
                    Icon(Icons.public, size: 14, color: dark),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF47544A),
                      ),
                    ),
                  ),
                ],
              ),
              if (rating != null && reviewCount != null) ...[
                const SizedBox(height: 5),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: Color(0xFFF5A623),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      rating!.toStringAsFixed(1),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: dark,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '($reviewCount)',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF47544A),
                      ),
                    ),
                  ],
                ),
              ],
              if (tripLabel != null && tripLabel!.isNotEmpty) ...[
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF5D4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    tripLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF274C28),
                    ),
                  ),
                ),
              ],
            ],
          );

          final interestIcons = Wrap(
            alignment: WrapAlignment.start,
            spacing: 3,
            runSpacing: 3,
            children: [
              for (final interest in interests.take(3))
                Tooltip(
                  message: interest,
                  child: Container(
                    width: compact ? 23 : 26,
                    height: compact ? 23 : 26,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF0F8DC),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _interestIcon(interest),
                      color: dark,
                      size: compact ? 14 : 16,
                    ),
                  ),
                ),
            ],
          );

          final viewButton = FilledButton(
            onPressed: onView,
            style: FilledButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              minimumSize: const Size(62, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: const StadiumBorder(),
              elevation: 2,
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  'View',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                SizedBox(width: 3),
                Icon(Icons.arrow_forward, size: 13),
              ],
            ),
          );

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              photo,
              const SizedBox(width: 9),
              Expanded(child: details),
              const SizedBox(width: 6),
              SizedBox(
                width: compact ? 70 : 88,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (interests.isNotEmpty) interestIcons,
                    const SizedBox(height: 9),
                    Align(alignment: Alignment.centerRight, child: viewButton),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class TravelerCardData {
  const TravelerCardData({
    this.id,
    required this.name,
    required this.subtitle,
    required this.interests,
    this.photoUrl,
    this.isVerified = false,
    this.rating,
    this.reviewCount,
    this.tripLabel,
    this.isOnline = false,
    this.biography,
    this.tripMatchPercentage,
  });

  /// The traveler's account id when the card comes from the live service;
  /// null for preview fixtures.
  final String? id;
  final String name;
  final String subtitle;
  final List<String> interests;
  final String? photoUrl;
  final bool isVerified;
  final double? rating;
  final int? reviewCount;
  final String? tripLabel;
  final bool isOnline;
  final String? biography;
  final int? tripMatchPercentage;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TravelerCardData && id != null && id == other.id);

  @override
  int get hashCode => id?.hashCode ?? identityHashCode(this);
}
