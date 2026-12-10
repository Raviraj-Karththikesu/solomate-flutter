import 'package:flutter/material.dart';

import '../../core/theme/solo_colors.dart';

/// The green landscape banner used by the module tabs in the approved designs
/// (Trip Planner, Connect Me, HelpMe): the Sri Lankan hills behind a white
/// title and one line of subtitle.
PreferredSizeWidget soloHeroAppBar({
  required String title,
  required String subtitle,
  List<Widget> actions = const [],
  PreferredSizeWidget? bottom,
  bool showBack = false,
}) {
  return AppBar(
    automaticallyImplyLeading: showBack,
    foregroundColor: Colors.white,
    backgroundColor: SoloColors.brand,
    toolbarHeight: 92,
    titleSpacing: 16,
    actions: actions,
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 24,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          maxLines: 2,
        ),
      ],
    ),
    flexibleSpace: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/home/home_hero.jpg',
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          excludeFromSemantics: true,
          errorBuilder: (context, error, stack) =>
              ColoredBox(color: SoloColors.brand),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x88000000), Color(0xCC073F2C)],
            ),
          ),
        ),
      ],
    ),
    bottom: bottom,
  );
}

/// A tab bar that reads on the hero banner.
TabBar soloHeroTabBar(List<Widget> tabs) => TabBar(
  tabs: tabs,
  labelColor: Colors.white,
  unselectedLabelColor: Colors.white70,
  indicatorColor: const Color(0xFFC9EC74),
  dividerColor: Colors.transparent,
);
