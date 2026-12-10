import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../widgets/help_me_cancel_sheet.dart';
import '../../../../core/theme/solo_colors.dart';

class HelpMeMatchedScreen extends StatelessWidget {
  const HelpMeMatchedScreen({
    super.key,
    this.previewMode = false,
    this.onCancel,
    this.helperName,
    this.statusLabel,
    this.progressDone = 0,
    this.liveTracking,
    this.etaLabel,
    this.pickupLabel,
    this.distanceLabel,
  });

  final bool previewMode;
  final VoidCallback? onCancel;

  /// Live data. When [helperName] is set the screen shows a confirmed match.
  final String? helperName;
  final String? statusLabel;

  /// How many of the four progress steps are done.
  final int progressDone;

  /// The live map of the helper; replaces the "unavailable" placeholder.
  final Widget? liveTracking;
  final String? etaLabel;
  final String? pickupLabel;
  final String? distanceLabel;

  bool get _confirmed => previewMode || helperName != null;

  static const forest = Color(0xFF073F2C);
  static const green = Color(0xFF009C35);
  static const mint = Color(0xFFE7FAEF);
  static const muted = Color(0xFF607570);

  void _notice(BuildContext context) {
    SoloNotice.of(context).show(
      const NoticeMessage(kind: NoticeKind.error, content: Text('This feature is not connected yet.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: mint,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final heroHeight = constraints.maxWidth * (240 / 1024);

            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: heroHeight,
                    child: _hero(context),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: heroHeight - 18),
                      Container(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                        decoration: const BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _successSection(),

                            const SizedBox(height: 8),

                            _helperCard(context),

                            const SizedBox(height: 5),

                            _trackingCard(),

                            const SizedBox(height: 8),

                            _requestProgress(),

                            const SizedBox(height: 10),

                            _cancelButton(context),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/help_me/illustrations/matched_helper_header.webp',
          fit: BoxFit.cover,
          alignment: Alignment.center,
          filterQuality: FilterQuality.high,
        ),
        Positioned(
          top: 0,
          left: 0,
          child: IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.transparent,
            ),
          ),
        ),
      ],
    );
  }

  Widget _successSection() {
    return Column(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeOutBack,
          builder: (context, value, child) {
            return Transform.scale(scale: value, child: child);
          },
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: _confirmed
                    ? const [Color(0xFF39D300), Color(0xFF009C35)]
                    : const [Color(0xFF94B5A5), Color(0xFF607570)],
              ),
            ),
            child: Icon(
              _confirmed ? Icons.check_rounded : Icons.info_outline_rounded,
              color: Colors.white,
              size: 29,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _confirmed ? "We've found your helper!" : 'Helper match status',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 23,
            color: forest,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          previewMode
              ? 'Local preview - no real helper assigned.'
              : (statusLabel ?? 'Waiting for confirmed helper details.'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: muted, height: 1.4),
        ),
      ],
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: SoloColors.surface,
      borderRadius: BorderRadius.circular(21),
      boxShadow: const [
        BoxShadow(
          color: Color(0x10073F2C),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    );
  }

  Widget _helperCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.person_rounded, size: 38, color: green),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      helperName ?? 'Helper details',
                      key: const Key('matched_helper_name'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: forest,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Row(
                      children: [
                        Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                        SizedBox(width: 4),
                        Text(
                          '--',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: forest,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const AppText(
                      'SoloMate Traveler',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
              ),

              _contactAction(context, Icons.call_rounded, 'Call'),

              const SizedBox(width: 5),

              _contactAction(context, Icons.chat_bubble_rounded, 'Message'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _contactAction(BuildContext context, IconData icon, String label) {
    return SizedBox(
      width: 48,
      child: Column(
        children: [
          Material(
            color: mint,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: label,
              onPressed: () => _notice(context),
              icon: Icon(icon, color: green, size: 22),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: forest,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _trackingCard() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.my_location_rounded, color: green, size: 23),
              SizedBox(width: 6),
              Expanded(
                child: AppText(
                  'Track Helper Location',
                  style: TextStyle(
                    fontSize: 15,
                    color: forest,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 5),

          liveTracking ??
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFDDF6D7), Color(0xFFB6E4C5)],
                  ),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.location_searching_rounded,
                      color: green,
                      size: 30,
                    ),
                    SizedBox(height: 5),
                    AppText(
                      'Helper location',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: forest,
                      ),
                    ),
                    SizedBox(height: 5),
                    AppText(
                      'Live tracking unavailable',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),

          const SizedBox(height: 4),

          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _trackingMetric(
                    Icons.directions_car_outlined,
                    'Estimated arrival',
                    etaLabel ?? '--',
                  ),
                ),
                Container(width: 1, height: 38, color: const Color(0xFFBDD5C9)),
                const SizedBox(width: 8),
                Expanded(
                  child: _trackingMetric(
                    Icons.location_on_outlined,
                    'Pickup location',
                    pickupLabel ?? 'Unavailable',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 4),

          Center(
            child: Text(
              'Distance: ${distanceLabel ?? '--'}',
              key: const Key('matched_distance'),
              style: const TextStyle(
                color: muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trackingMetric(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, color: green, size: 24),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 10, color: muted)),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  color: forest,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _requestProgress() {
    const labels = [
      'Request\nSent',
      'Helper\nMatched',
      'Helper\nArriving',
      'Completed',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppText(
          'Request Progress',
          style: TextStyle(
            fontSize: 17,
            color: forest,
            fontWeight: FontWeight.w900,
          ),
        ),

        const SizedBox(height: 8),

        Stack(
          children: [
            Positioned(
              left: 33,
              right: 33,
              top: 13,
              child: Container(height: 3, color: const Color(0xFFC7D4CE)),
            ),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(labels.length, (index) {
                final done = previewMode ? index < 2 : index < progressDone;

                return Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 29,
                        height: 29,
                        decoration: BoxDecoration(
                          color: done ? green : Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: done ? green : const Color(0xFFB6C5BE),
                            width: 2,
                          ),
                        ),
                        child: done
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 19,
                              )
                            : null,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        labels[index],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.3,
                          color: done ? forest : muted,
                          fontWeight: FontWeight.w700,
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
    );
  }

  Widget _cancelButton(BuildContext context) {
    return OutlinedButton.icon(
      onPressed:
          onCancel ??
          () {
            HelpMeCancelSheet.show(context);
          },
      style: OutlinedButton.styleFrom(
        foregroundColor: forest,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: green, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      icon: const Icon(Icons.close_rounded),
      label: const AppText(
        'Cancel Request',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
      ),
    );
  }
}
