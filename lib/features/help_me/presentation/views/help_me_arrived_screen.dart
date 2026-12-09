import 'package:flutter/material.dart';

import '../../../../core/theme/solo_colors.dart';

class HelpMeArrivedScreen extends StatelessWidget {
  const HelpMeArrivedScreen({
    super.key,
    this.previewMode = false,
    this.helperName,
    this.helperPhotoUrl,
    this.rating,
    this.completedHelps,
    this.distanceLabel,
    this.arrivalConfirmed = false,
    this.onCall,
    this.onMessage,
    this.onComplete,
  });

  final String? helperName;
  final String? helperPhotoUrl;
  final double? rating;
  final int? completedHelps;
  final String? distanceLabel;
  final bool arrivalConfirmed;
  final bool previewMode;

  final VoidCallback? onCall;
  final VoidCallback? onMessage;
  final VoidCallback? onComplete;

  static Color get forest => SoloColors.brand;
  static const green = Color(0xFF159447);
  static Color get cream => SoloColors.background;
  static const mint = Color(0xFFDFF5D5);

  void _notice(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This feature is not connected yet.')),
    );
  }

  BoxDecoration _panel() {
    return BoxDecoration(
      color: cream,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: Color(0x15000000),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoloColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(5, 0, 5, 8),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: SoloColors.surface,
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x18000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Stack(
                        children: [
                          _arrivalBanner(),
                          Positioned(
                            top: 3,
                            right: 3,
                            child: Material(
                              color: const Color(0xCC073F2C),
                              shape: const CircleBorder(),
                              child: IconButton(
                                tooltip: 'Back',
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 21,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _trackingPanel(),
                      const SizedBox(height: 4),
                      _helperCard(context),
                      const SizedBox(height: 5),
                      _progressPanel(),
                      const SizedBox(height: 5),
                      _nextPanel(),
                      const SizedBox(height: 7),
                      _completeButton(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _arrivalBanner() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(minHeight: 92),
        decoration: const BoxDecoration(color: mint),
        child: Stack(
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: .42,
                  heightFactor: 1,
                  child: Image.asset(
                    'assets/help_me/illustrations/helper_arrived_banner.webp',
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFFEAF8E4),
                      Color(0xFFEAF8E4),
                      Color(0x00FFFFFF),
                    ],
                    stops: [0, .55, .92],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 22,
                    backgroundColor: green,
                    child: Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 65),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Helper Arrived!',
                            style: TextStyle(
                              color: forest,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            arrivalConfirmed
                                ? 'Your helper has reached your location.'
                                : 'Arrival screen preview.',
                            style: TextStyle(
                              fontSize: 12,
                              color: forest,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _trackingPanel() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE0F4D4), Color(0xFFAEDDB2), Color(0xFFD8EDCA)],
        ),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          const SizedBox(height: 4),
          const Icon(Icons.location_on_rounded, color: green, size: 30),
          const SizedBox(height: 5),
          Text(
            'Location Tracking',
            style: TextStyle(
              color: forest,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            'Live map unavailable',
            style: TextStyle(fontSize: 12, color: forest),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: SoloColors.surface,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on_outlined, color: forest, size: 20),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Distance: ${distanceLabel ?? "--"}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: forest,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  arrivalConfirmed ? 'ETA: Arrived' : 'ETA: --',
                  style: const TextStyle(
                    color: green,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _helperCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: _panel(),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              width: 62,
              height: 62,
              child: helperPhotoUrl == null
                  ? const ColoredBox(
                      color: mint,
                      child: Icon(Icons.person_rounded, color: green, size: 39),
                    )
                  : Image.network(
                      helperPhotoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const ColoredBox(
                          color: mint,
                          child: Icon(Icons.person_rounded, color: green),
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  helperName ?? 'Helper details',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: forest,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'SoloMate Traveler',
                    style: TextStyle(
                      color: forest,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Colors.amber,
                      size: 19,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        '${rating?.toStringAsFixed(1) ?? "--"} '
                        '(${completedHelps ?? "--"} helps)',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          _contactButton(
            icon: Icons.call,
            tooltip: 'Call helper',
            colors: const [Color(0xFF00D957), Color(0xFF00851E)],
            onTap: onCall ?? () => _notice(context),
          ),
          const SizedBox(width: 7),
          _contactButton(
            icon: Icons.chat_bubble_rounded,
            tooltip: 'Message helper',
            colors: const [Color(0xFF00A8FF), Color(0xFF0048D6)],
            onTap: onMessage ?? () => _notice(context),
          ),
        ],
      ),
    );
  }

  Widget _contactButton({
    required IconData icon,
    required String tooltip,
    required List<Color> colors,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, color: Colors.white, size: 23),
      ),
    );
  }

  Widget _progressPanel() {
    const labels = [
      'Request\nSent',
      'Accepted\nby Helper',
      'On the\nWay',
      'Arrived',
      'Completed',
    ];

    return Container(
      padding: const EdgeInsets.all(7),
      decoration: _panel(),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Request Progress',
                  style: TextStyle(
                    fontSize: 17,
                    color: forest,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Icon(Icons.sensors, color: green, size: 18),
              SizedBox(width: 4),
              Text(
                'Tracking offline',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: forest,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Stack(
            children: [
              Positioned(
                top: 15,
                left: 25,
                right: 25,
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Container(
                        height: 3,
                        color: arrivalConfirmed ? green : Colors.grey.shade300,
                      ),
                    ),
                    Expanded(
                      child: Container(height: 3, color: Colors.grey.shade300),
                    ),
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(labels.length, (index) {
                  final done = arrivalConfirmed && index < 4;
                  final current = arrivalConfirmed && index == 3;

                  return Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: done ? green : Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: done ? green : Colors.grey.shade400,
                              width: 2,
                            ),
                            boxShadow: current
                                ? const [
                                    BoxShadow(
                                      color: Color(0x5500AA20),
                                      spreadRadius: 5,
                                    ),
                                  ]
                                : null,
                          ),
                          child: done
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 21,
                                )
                              : null,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          labels[index],
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            color: done ? forest : Colors.grey.shade600,
                            fontWeight: current
                                ? FontWeight.w900
                                : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _nextPanel() {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: _panel(),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            height: 60,
            child: Image.asset(
              'assets/help_me/illustrations/helper_arrived_next.webp',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          Container(
            width: 1,
            height: 65,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: const Color(0xFFC9D0C8),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "What's Next?",
                  style: TextStyle(
                    fontSize: 20,
                    color: forest,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Confirm that you have received the help and complete the request.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Color(0xFF53636A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _completeButton(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF009C16), Color(0xFF006B10)],
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(25),
          onTap: (arrivalConfirmed || previewMode) && onComplete != null
              ? onComplete
              : () => _notice(context),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_rounded, color: Colors.white, size: 29),
              SizedBox(width: 9),
              Text(
                'Mark as Completed',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
