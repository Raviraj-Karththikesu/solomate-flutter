import 'package:flutter/material.dart';

class HelpMeHeader extends StatelessWidget {
  const HelpMeHeader({
    super.key,
    this.onBack,
    this.onNotifications,
    this.onProfile,
    this.onMenu,
    this.subtitle = '',
  });

  final VoidCallback? onBack;
  final VoidCallback? onNotifications;
  final VoidCallback? onProfile;
  final VoidCallback? onMenu;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 112,
      width: double.infinity,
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
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF034038),
                  Color(0xE6034038),
                  Color(0x10034038),
                ],
                stops: [0, .45, 1],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 44,
                        height: 40,
                        child: IconButton(
                          tooltip: onBack != null ? 'Back' : 'Menu',
                          onPressed: onBack ?? onMenu,
                          icon: Icon(
                            onBack != null
                                ? Icons.arrow_back
                                : Icons.menu_rounded,
                            color: Colors.white,
                            size: 23,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: Image.asset(
                            'assets/branding/logo/solomate_logo_transparent.png',
                            height: 58,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        height: 40,
                        child: onNotifications == null
                            ? null
                            : IconButton(
                                tooltip: 'Notifications',
                                onPressed: onNotifications,
                                icon: const Icon(
                                  Icons.notifications_none,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Text(
                      'HelpMe',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
