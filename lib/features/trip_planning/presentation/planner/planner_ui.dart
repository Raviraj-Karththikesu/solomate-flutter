import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_palette.dart';
import '../../../home/presentation/widgets/destination_photo.dart';
import '../../domain/trip_models.dart';

/// Shared look of the Trip Planner screens (Appendix B "Trip Planning User
/// Journey"): green brand bar, photo banner with the screen title, a white
/// rounded sheet for the content and a pinned footer for the main action.
abstract final class PlannerColors {
  static const green = Color(0xFF00794B);
  static const deepGreen = Color(0xFF005B40);
  static const brightGreen = Color(0xFF00A270);
  static const bar = Color(0xFF00645A);
  static const mint = Color(0xFFECF9EE);
  static const edge = Color(0xFFD2E6DA);
  static const ink = Color(0xFF131C24);
  static const muted = Color(0xFF5B6B63);
  static const page = Color(0xFFEDF4F1);
}

/// One planner screen.
final class PlannerScaffold extends StatelessWidget {
  const PlannerScaffold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.footer,
    this.onBack,
    this.banner = 'assets/images/home/home_hero.jpg',
    this.bannerHeight = 112,
    this.actions = const [],
    this.scrollKey,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? footer;
  final VoidCallback? onBack;
  final String banner;
  final double bannerHeight;
  final List<Widget> actions;
  final Key? scrollKey;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PlannerColors.page,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Material(
              color: Colors.white,
              child: Column(
                children: [
                  _BrandBar(onBack: onBack, actions: actions),
                  Expanded(
                    child: ListView(
                      key: scrollKey,
                      padding: EdgeInsets.zero,
                      children: [
                        _Banner(
                          image: banner,
                          height: bannerHeight,
                          title: title,
                          subtitle: subtitle,
                        ),
                        Transform.translate(
                          offset: const Offset(0, -18),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(22),
                              ),
                            ),
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: children,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (footer != null)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                        child: footer,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _BrandBar extends StatelessWidget {
  const _BrandBar({required this.onBack, required this.actions});

  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      color: PlannerColors.bar,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 52),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.landscape_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'SoloMate',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 18,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: Colors.white54,
                  ),
                  const AppText(
                    'Trip Planner',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: 'Back',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
            ),
          if (actions.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: IconTheme(
                data: const IconThemeData(color: Colors.white),
                child: Row(mainAxisSize: MainAxisSize.min, children: actions),
              ),
            ),
        ],
      ),
    );
  }
}

final class _Banner extends StatelessWidget {
  const _Banner({
    required this.image,
    required this.height,
    required this.title,
    required this.subtitle,
  });

  final String image;
  final double height;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.fromLTRB(22, 6, 16, 24),
      decoration: BoxDecoration(
        color: PlannerColors.deepGreen,
        image: DecorationImage(
          image: AssetImage(image),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.34),
            BlendMode.darken,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 25,
              height: 1.1,
              color: Colors.white,
              shadows: [Shadow(blurRadius: 6, color: Colors.black54)],
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  shadows: [Shadow(blurRadius: 6, color: Colors.black54)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bold section heading.
final class PlannerHeading extends StatelessWidget {
  const PlannerHeading(this.text, {super.key, this.size = 18, this.trailing});

  final String text;
  final double size;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final title = AppText(text,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: PlannerColors.ink,
        height: 1.2,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: trailing == null
          ? title
          : Row(
              children: [
                Expanded(child: title),
                trailing!,
              ],
            ),
    );
  }
}

/// White card with the planner border.
final class PlannerPanel extends StatelessWidget {
  const PlannerPanel({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            padding: padding ?? const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: PlannerColors.edge),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D002617),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Green gradient pill for the main action, or an outlined pill.
final class PlannerButton extends StatelessWidget {
  const PlannerButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final foreground = primary ? Colors.white : PlannerColors.green;

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AppText(label,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: primary ? 16 : 13.5,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
            ),
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 6),
          Icon(trailingIcon, size: 18, color: foreground),
        ],
      ],
    );

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: primary
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [PlannerColors.brightGreen, PlannerColors.deepGreen],
                )
              : null,
          color: primary ? null : const Color(0xFFF6FFF6),
          border: primary ? null : Border.all(color: PlannerColors.edge),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(32),
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: primary ? 50 : 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Center(child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two buttons side by side.
final class PlannerPair extends StatelessWidget {
  const PlannerPair(this.left, this.right, {super.key});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: left),
      const SizedBox(width: 10),
      Expanded(child: right),
    ],
  );
}

/// Small "+ Add" / "Added" toggle used in place rows.
final class PlannerAddChip extends StatelessWidget {
  const PlannerAddChip({super.key, required this.added, required this.onTap});

  final bool added;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: added ? PlannerColors.green : PlannerColors.mint,
      shape: const StadiumBorder(side: BorderSide(color: PlannerColors.edge)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            added ? 'Added' : '+ Add',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: added ? Colors.white : PlannerColors.green,
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded place photo (bundled image chosen from the place and district name).
final class PlannerPhoto extends StatelessWidget {
  const PlannerPhoto({
    super.key,
    required this.name,
    this.district = '',
    this.width = 84,
    this.height = 66,
    this.imageUrl,
  });

  final String name;
  final String district;
  final double width;
  final double height;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: height,
        child: DestinationPhoto(
          name: name,
          district: district,
          imageUrl: imageUrl,
        ),
      ),
    );
  }
}

/// A place row: photo, name, secondary line and a trailing control.
final class PlannerPlaceRow extends StatelessWidget {
  const PlannerPlaceRow({
    super.key,
    required this.name,
    required this.subtitle,
    this.district = '',
    this.number,
    this.trailing,
    this.onTap,
    this.imageUrl,
  });

  final String name;
  final String subtitle;
  final String district;
  final int? number;
  final Widget? trailing;
  final String? imageUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PlannerPanel(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          if (number != null) ...[
            CircleAvatar(
              radius: 13,
              backgroundColor: PlannerColors.green,
              child: Text(
                '$number',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          PlannerPhoto(
            name: name,
            district: district,
            imageUrl: imageUrl,
            width: number == null ? 84 : 70,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: PlannerColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: PlannerColors.muted,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
  }
}

/// Icon + label + value column used in overview strips.
final class PlannerStat extends StatelessWidget {
  const PlannerStat({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: PlannerColors.green),
          const SizedBox(height: 2),
          AppText(label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: PlannerColors.muted),
          ),
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: PlannerColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// A label/value line in the summary screens.
final class PlannerSummaryRow extends StatelessWidget {
  const PlannerSummaryRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: PlannerColors.green),
          const SizedBox(width: 12),
          Expanded(
            child: AppText(label,
              style: const TextStyle(color: PlannerColors.ink),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: PlannerColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A friendly message box for empty, error or warning states.
final class PlannerNotice extends StatelessWidget {
  const PlannerNotice(
    this.message, {
    super.key,
    this.icon = Icons.info_outline,
    this.color = PlannerColors.green,
    this.action,
  });

  final String message;
  final IconData icon;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: PlannerColors.ink),
                ),
              ),
            ],
          ),
          if (action != null)
            Align(alignment: Alignment.centerRight, child: action),
        ],
      ),
    );
  }
}

/// "2 Days / 1 Night", "1 Day".
String tripLengthLabel(int days) {
  if (days <= 1) return '1 Day';
  final nights = days - 1;
  return '$days Days / $nights ${nights == 1 ? 'Night' : 'Nights'}';
}

/// "Morning", "Afternoon" or "Evening" from a planned arrival.
String daySlot(DateTime? arrival) {
  if (arrival == null) return 'Planned';
  final hour = arrival.toLocal().hour;
  if (hour < 12) return 'Morning';
  if (hour < 17) return 'Afternoon';
  return 'Evening';
}

/// "Morning (08:00 - 09:00)".
String stopTiming(DateTime? arrival, DateTime? departure) {
  if (arrival == null) return 'Planned stop';
  final end = departure == null ? '' : ' - ${formatClock(departure)}';
  return '${daySlot(arrival)} (${formatClock(arrival)}$end)';
}

/// "1 h 30 min" for a visit length in minutes.
String visitLabel(int minutes) => formatDuration(minutes * 60);

/// Colours for a trip status chip.
(Color, Color) tripStatusColors(String status) => switch (status) {
  'InProgress' => (SoloPalette.informationSurface, SoloPalette.information),
  'Completed' => (SoloPalette.successSurface, SoloPalette.success),
  'Cancelled' => (SoloPalette.dangerSurface, SoloPalette.danger),
  _ => (SoloPalette.sage, SoloPalette.forest),
};

String tripStatusLabel(String status) => switch (status) {
  'InProgress' => 'In progress',
  '' => 'Unknown',
  _ => status,
};

final class TripStatusChip extends StatelessWidget {
  const TripStatusChip(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = tripStatusColors(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        tripStatusLabel(status),
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
