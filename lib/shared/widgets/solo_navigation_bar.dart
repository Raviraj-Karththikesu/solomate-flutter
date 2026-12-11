import 'package:flutter/material.dart';

import '../../core/routing/solo_router.dart';
import '../../core/localization/app_language.dart';

/// Shared navigation component for integrated Traveler features.
///
/// Only registered, available destinations should be supplied.
/// Navigation is controlled by the central application shell.
/// This widget does not grant authorization.
final class SoloNavigationBar extends StatelessWidget {
  const SoloNavigationBar({
    super.key,
    required this.selectedRoute,
    required this.availableRoutes,
    required this.onNavigate,
  });

  final String selectedRoute;
  final Set<String> availableRoutes;
  final ValueChanged<String> onNavigate;

  // Order and labels follow the approved Home design: Home, Explore,
  // Connect Me, Trip Planning, Help Me. Profile is reached from Home.
  static const _destinations = [
    (
      route: SoloRoutes.home,
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    (
      route: SoloRoutes.explore,
      label: 'Explore',
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore,
    ),
    (
      route: SoloRoutes.connectMe,
      label: 'Connect Me',
      icon: Icons.people_alt_outlined,
      selectedIcon: Icons.people_alt,
    ),
    (
      route: SoloRoutes.tripPlanning,
      label: 'Trip Planning',
      icon: Icons.map_outlined,
      selectedIcon: Icons.map,
    ),
    (
      route: SoloRoutes.helpMe,
      label: 'Help Me',
      icon: Icons.health_and_safety_outlined,
      selectedIcon: Icons.health_and_safety,
    ),
  ];

  static const _brand = Color(0xFF00794B);

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations
        .where((item) => availableRoutes.contains(item.route))
        .toList(growable: false);

    final selectedIndex = destinations.indexWhere(
      (item) => item.route == selectedRoute,
    );

    // Do not display incomplete or invalid navigation.
    if (destinations.length < 2 || selectedIndex < 0) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final active = dark ? theme.colorScheme.primary : _brand;
    final inactive = dark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xFF6B7A72);
    final pill = dark
        ? theme.colorScheme.primary.withValues(alpha: .18)
        : const Color(0xFFE3F4EA);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? theme.colorScheme.surface : Colors.white,
        border: Border(
          top: BorderSide(
            color: dark
                ? theme.colorScheme.outlineVariant
                : const Color(0xFFE4EBE7),
          ),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68.0 + (MediaQuery.textScalerOf(context).scale(11.5) - 11.5).clamp(0.0, 30.0).toDouble() * 2.4,
          child: Row(
            children: [
              for (var i = 0; i < destinations.length; i++)
                Expanded(
                  child: _NavItem(
                    key: Key('nav_${destinations[i].route}'),
                    label: appText(context, destinations[i].label),
                    icon: i == selectedIndex
                        ? destinations[i].selectedIcon
                        : destinations[i].icon,
                    selected: i == selectedIndex,
                    activeColor: active,
                    inactiveColor: inactive,
                    pillColor: pill,
                    onTap: () {
                      final target = destinations[i].route;
                      if (target != selectedRoute) onNavigate(target);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.pillColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final Color inactiveColor;
  final Color pillColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : inactiveColor;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightShape: BoxShape.rectangle,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: selected ? 52 : 40,
              height: 30,
              decoration: BoxDecoration(
                color: selected ? pillColor : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 23, color: color),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.1,
                  letterSpacing: .05,
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
