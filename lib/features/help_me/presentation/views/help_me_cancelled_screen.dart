import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_colors.dart';

class HelpMeCancelledScreen extends StatelessWidget {
  const HelpMeCancelledScreen({
    super.key,
    this.requestId,
    this.category,
    this.helperNotified = false,
    this.cancellationConfirmed = false,
    this.onBackToHelpMe,
    this.onRequestAgain,
  });

  final String? requestId;
  final String? category;
  final bool helperNotified;
  final bool cancellationConfirmed;
  final VoidCallback? onBackToHelpMe;
  final VoidCallback? onRequestAgain;

  static Color get forest => SoloColors.brand;
  static const green = Color(0xFF008514);
  static const cream = Color(0xFFFAF7EE);

  static const banner =
      'assets/help_me/illustrations/request_cancelled_banner.webp';

  static const traveler =
      'assets/help_me/illustrations/request_cancelled_traveler.webp';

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
              _header(context),
              Padding(
                padding: const EdgeInsets.fromLTRB(5, 0, 5, 8),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: SoloColors.surface,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x20000000),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _successBanner(),
                      const SizedBox(height: 5),
                      AppText(
                        'Request Cancelled',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                          color: forest,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cancellationConfirmed
                            ? 'Your help request has been cancelled successfully. Thank you for using SoloMate HelpMe.'
                            : 'Cancellation screen preview. No live request has been cancelled.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: Color(0xFF405653),
                        ),
                      ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(23),
                        child: AspectRatio(
                          aspectRatio: 4.3,
                          child: Image.asset(
                            traveler,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      _statusBadges(),
                      const SizedBox(height: 6),
                      _summaryCard(),
                      const SizedBox(height: 7),
                      _buttons(context),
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

  Widget _header(BuildContext context) {
    return SizedBox(
      height: 128,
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
                  Color(0x88034038),
                  Color(0x00034038),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    Expanded(
                      child: Center(
                        child: Image.asset(
                          'assets/branding/logo/solomate_logo_transparent.png',
                          height: 38,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.handshake_outlined,
                      color: Colors.white,
                      size: 32,
                    ),
                    const SizedBox(width: 9),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppText(
                          'HelpMe',
                          style: TextStyle(
                            fontSize: 25,
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Container(
                          width: 104,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFEB43),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Padding(
                  padding: EdgeInsets.only(left: 47),
                  child: Text(
                    'Your help request status.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _successBanner() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final imageHeight = constraints.maxWidth / 3.8;

        return SizedBox(
          height: imageHeight + 30,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  width: double.infinity,
                  height: imageHeight,
                  child: Image.asset(
                    banner,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
              Positioned(
                top: imageHeight - 30,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOutBack,
                  builder: (context, value, child) {
                    return Transform.scale(scale: value, child: child);
                  },
                  child: Container(
                    width: 60,
                    height: 60,
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: Color(0xFFDDF7CE),
                      shape: BoxShape.circle,
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF16CB00), Color(0xFF008B08)],
                        ),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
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

  Widget _statusBadges() {
    return Row(
      children: [
        Expanded(
          child: _badge(
            icon: Icons.notifications_none_rounded,
            text: helperNotified ? 'Helper notified' : 'Notification pending',
            background: const Color(0xFFDDF6CE),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _badge(
            text: cancellationConfirmed
                ? 'Status: Cancelled'
                : 'Status: Preview',
            background: cream,
          ),
        ),
      ],
    );
  }

  Widget _badge({
    IconData? icon,
    required String text,
    required Color background,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 35),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, color: green, size: 20),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: forest,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard() {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEEECE4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 7,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            'Request Summary',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: forest,
            ),
          ),
          const SizedBox(height: 6),
          IntrinsicHeight(
            child: Row(
              children: [
                _summaryItem(
                  Icons.confirmation_number_outlined,
                  'Request ID',
                  requestId ?? '--',
                ),
                const VerticalDivider(
                  width: 15,
                  thickness: 1,
                  color: Color(0xFFCDD0CA),
                ),
                _summaryItem(
                  Icons.location_on_outlined,
                  'Category',
                  category ?? '--',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryItem(IconData icon, String label, String value) {
    return Expanded(
      child: Row(
        children: [
          Icon(icon, color: green, size: 27),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: forest,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buttons(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: onBackToHelpMe ?? () => Navigator.of(context).maybePop(),
          style: FilledButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
            ),
          ),
          child: const AppText(
            'Back to HelpMe',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: 4),
        OutlinedButton(
          onPressed: onRequestAgain,
          style: OutlinedButton.styleFrom(
            foregroundColor: forest,
            minimumSize: const Size.fromHeight(46),
            side: const BorderSide(color: green, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
            ),
          ),
          child: const AppText(
            'Request Help Again',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}
