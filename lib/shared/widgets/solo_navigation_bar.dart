import 'package:flutter/material.dart';

import '../../core/routing/solo_router.dart';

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
      selectedIcon: Icons.home,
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
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups,
    ),
    (
      route: SoloRoutes.tripPlanning,
      label: 'Trip Planning',
      icon: Icons.event_note_outlined,
      selectedIcon: Icons.event_note,
    ),
    (
      route: SoloRoutes.helpMe,
      label: 'Help Me',
      icon: Icons.health_and_safety_outlined,
      selectedIcon: Icons.health_and_safety,
    ),
  ];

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

    final bar = NavigationBar(
      selectedIndex: selectedIndex,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: [
        for (final item in destinations)
          NavigationDestination(
            icon: Icon(item.icon),
            selectedIcon: Icon(item.selectedIcon),
            label: item.label,
          ),
      ],
      onDestinationSelected: (index) {
        if (index < 0 || index >= destinations.length) {
          return;
        }

        final target = destinations[index].route;

        if (target != selectedRoute) {
          onNavigate(target);
        }
      },
    );

    // Floating rounded bar with a lime pill behind the selected item (Home design).
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Material(
          color:
              theme.navigationBarTheme.backgroundColor ??
              theme.colorScheme.surface,
          elevation: 6,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(30),
          clipBehavior: Clip.antiAlias,
          child: NavigationBarTheme(
            data: theme.navigationBarTheme.copyWith(
              backgroundColor: Colors.transparent,
              indicatorColor: dark
                  ? null
                  : const Color(0xFFC9EC74).withValues(alpha: .7),
              indicatorShape: const StadiumBorder(),
              labelTextStyle: WidgetStatePropertyAll(
                theme.textTheme.labelSmall?.copyWith(fontSize: 11, height: 1.1),
              ),
              height: 68,
            ),
            child: bar,
          ),
        ),
      ),
    );
  }
}
