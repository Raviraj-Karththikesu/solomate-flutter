import 'package:flutter/material.dart';

class HelpMeSearchHeader extends StatelessWidget {
  const HelpMeSearchHeader({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = (constraints.maxWidth * 0.40)
            .clamp(112.0, 220.0)
            .toDouble();

        return SizedBox(
          width: double.infinity,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/help_me/illustrations/'
                'searching_helper_banner.png',
                fit: BoxFit.cover,
                alignment: Alignment.center,
                filterQuality: FilterQuality.high,
              ),
              Positioned(
                top: 10,
                left: 12,
                child: Material(
                  color: const Color(0xB3073F2C),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Back',
                    onPressed: onBack,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
