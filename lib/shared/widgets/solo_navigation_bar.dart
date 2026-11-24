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

  static const _destinations = [
    (
      route: SoloRoutes.home,
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
    ),
    (
      route: SoloRoutes.tripPlanning,
      label: 'Trips',
      icon: Icons.map_outlined,
      selectedIcon: Icons.map,
    ),
    (
      route: SoloRoutes.connectMe,
      label: 'Connect Me',
      icon: Icons.send_outlined,
      selectedIcon: Icons.send,
    ),
    (
      route: SoloRoutes.helpMe,
      label: 'HelpMe',
      icon: Icons.volunteer_activism_outlined,
      selectedIcon: Icons.volunteer_activism,
    ),
    (
      route: SoloRoutes.profileSettings,
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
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

    return NavigationBar(
      selectedIndex: selectedIndex,
      labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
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
  }
}
