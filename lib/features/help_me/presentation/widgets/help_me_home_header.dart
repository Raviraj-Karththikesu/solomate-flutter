import 'package:flutter/material.dart';

class HelpMeHomeHeader extends StatelessWidget {
  const HelpMeHomeHeader({super.key, this.onMenu, this.onNotifications});

  final VoidCallback? onMenu;
  final VoidCallback? onNotifications;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 132,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/help_me/headers/helpme_header.webp',
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            filterQuality: FilterQuality.high,
          ),

          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xE6034038),
                  Color(0x99034038),
                  Color(0x00034038),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 40,
                      height: 37,
                      child: IconButton(
                        tooltip: 'Menu',
                        onPressed: onMenu,
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),

                    Expanded(
                      child: Center(
                        child: Image.asset(
                          'assets/branding/logo/'
                          'solomate_logo_transparent.png',
                          height: 30,
                          fit: BoxFit.contain,
                          color: Colors.white,
                          colorBlendMode: BlendMode.srcIn,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),

                    const SizedBox(width: 40),
                  ],
                ),

                const SizedBox(height: 3),

                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.handshake_outlined,
                        size: 37,
                        color: Colors.white,
                      ),

                      const SizedBox(width: 9),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'HelpMe',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                height: 1.05,
                              ),
                            ),

                            const SizedBox(height: 4),

                            Row(
                              children: [
                                _underline(42),
                                const SizedBox(width: 8),
                                _underline(34),
                              ],
                            ),

                            const SizedBox(height: 6),

                            const Text(
                              'Quick assistance from\n'
                              'nearby SoloMate travelers\n'
                              'whenever you need it.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                height: 1.15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _underline(double width) {
    return Container(
      width: width,
      height: 3,
      decoration: BoxDecoration(
        color: const Color(0xFFD5EA28),
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}
