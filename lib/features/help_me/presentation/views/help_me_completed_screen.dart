import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_colors.dart';

class HelpMeCompletedScreen extends StatefulWidget {
  const HelpMeCompletedScreen({
    super.key,
    this.helperName,
    this.helperPhotoUrl,
    this.helperRating,
    this.completedHelps,
    this.completionConfirmed = false,
    this.onCall,
    this.onMessage,
    this.onSubmitFeedback,
    this.onBackToHelpMe,
  });

  final String? helperName;
  final String? helperPhotoUrl;
  final double? helperRating;
  final int? completedHelps;
  final bool completionConfirmed;

  final VoidCallback? onCall;
  final VoidCallback? onMessage;
  final VoidCallback? onBackToHelpMe;
  final Future<void> Function(int rating, String feedback)? onSubmitFeedback;

  @override
  State<HelpMeCompletedScreen> createState() => _HelpMeCompletedScreenState();
}

class _HelpMeCompletedScreenState extends State<HelpMeCompletedScreen> {
  static Color get forest => SoloColors.brand;
  static const green = Color(0xFF008B29);
  static const mint = Color(0xFFE6F5D9);
  static Color get cream => SoloColors.background;

  final _feedback = TextEditingController();

  int _rating = 0;
  bool _submitting = false;
  bool _submitted = false;

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  void _notice(String message, {NoticeKind kind = NoticeKind.info}) {
    SoloNotice.of(context)
        .show(NoticeMessage(kind: kind, content: Text(message)));
  }

  Future<void> _submit() async {
    if (_submitting || _submitted) return;

    if (_rating == 0) {
      _notice('Please select a star rating.', kind: NoticeKind.warning);
      return;
    }

    if (!widget.completionConfirmed || widget.onSubmitFeedback == null) {
      _notice('Feedback submission is not connected yet.');
      return;
    }

    setState(() => _submitting = true);

    try {
      await widget.onSubmitFeedback!(_rating, _feedback.text.trim());

      if (!mounted) return;

      setState(() => _submitted = true);
      _notice('Thank you for your feedback.', kind: NoticeKind.success);
    } catch (_) {
      if (!mounted) return;
      _notice('Unable to submit feedback. Please try again.', kind: NoticeKind.error);
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  BoxDecoration _panel(Color color) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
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
                padding: const EdgeInsets.fromLTRB(5, 0, 5, 10),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: _panel(Colors.white),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _successSection(),
                      const SizedBox(height: 8),
                      _helperCard(),
                      const SizedBox(height: 6),
                      _ratingCard(),
                      const SizedBox(height: 6),
                      _feedbackField(),
                      const SizedBox(height: 7),
                      _submitButton(),
                      const SizedBox(height: 5),
                      _backButton(),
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

  Widget _successSection() {
    return Column(
      children: [
        SizedBox(
          height: 88,
          width: double.infinity,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: 0,
                right: 12,
                child: Image.asset(
                  'assets/help_me/illustrations/helper_arrived_next.webp',
                  width: 100,
                  height: 72,
                  fit: BoxFit.contain,
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutBack,
                builder: (context, value, child) {
                  return Transform.scale(scale: value, child: child);
                },
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 5),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF17D000), Color(0xFF007821)],
                    ),
                    boxShadow: const [
                      BoxShadow(color: Color(0x33009900), blurRadius: 15),
                    ],
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        AppText(
          'Help Request Completed!',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: forest,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 110,
          height: 5,
          decoration: BoxDecoration(
            color: const Color(0xFFB7E600),
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.completionConfirmed
              ? 'Your help request has been successfully completed. Thank you for using SoloMate HelpMe.'
              : 'Completion screen preview. No live request has been completed.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            height: 1.45,
            color: Color(0xFF45545D),
          ),
        ),
      ],
    );
  }

  Widget _helperCard() {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: _panel(mint),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 65,
              height: 65,
              child: widget.helperPhotoUrl == null
                  ? const ColoredBox(
                      color: Color(0xFFD2EDBE),
                      child: Icon(Icons.person_rounded, color: green, size: 40),
                    )
                  : Image.network(
                      widget.helperPhotoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.person_rounded,
                          color: green,
                          size: 40,
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.helperName ?? 'Helper details',
                  style: TextStyle(
                    color: forest,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                AppText(
                  'SoloMate Helper',
                  style: TextStyle(
                    color: forest,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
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
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${widget.helperRating?.toStringAsFixed(1) ?? "--"} '
                        '(${widget.completedHelps ?? "--"} helps)',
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
          _contactButton(Icons.call, 'Call helper', green, widget.onCall),
          const SizedBox(width: 7),
          _contactButton(
            Icons.chat_bubble_rounded,
            'Message helper',
            const Color(0xFF006DE9),
            widget.onMessage,
          ),
        ],
      ),
    );
  }

  Widget _contactButton(
    IconData icon,
    String tooltip,
    Color color,
    VoidCallback? callback,
  ) {
    return Material(
      color: color,
      elevation: 3,
      borderRadius: BorderRadius.circular(13),
      child: IconButton(
        tooltip: tooltip,
        onPressed:
            callback ?? () => _notice('This feature is not connected yet.'),
        icon: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }

  Widget _ratingCard() {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: _panel(cream),
      child: Column(
        children: [
          AppText(
            'Rate Your Helper',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: forest,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          const AppText(
            'How was your experience with your helper?',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF45545D)),
          ),
          const SizedBox(height: 5),
          Row(
            children: List.generate(5, (index) {
              final value = index + 1;

              return Expanded(
                child: IconButton(
                  tooltip: 'Rate $value out of 5',
                  onPressed: _submitting || _submitted
                      ? null
                      : () => setState(() => _rating = value),
                  icon: Icon(
                    value <= _rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: value <= _rating
                        ? const Color(0xFFFFBB00)
                        : Colors.grey,
                    size: 36,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _feedbackField() {
    return TextField(
      controller: _feedback,
      enabled: !_submitting && !_submitted,
      maxLength: 200,
      minLines: 1,
      maxLines: 4,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.edit_outlined, color: green),
        hint: AppText('Share your feedback (optional)...'),
        hintStyle: const TextStyle(fontSize: 13),
        filled: true,
        fillColor: SoloColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
      ),
    );
  }

  Widget _submitButton() {
    return FilledButton.icon(
      onPressed: _submitting || _submitted ? null : _submit,
      style: FilledButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      ),
      icon: Icon(
        _submitted ? Icons.check_circle_outline : Icons.thumb_up_alt_outlined,
        size: 26,
      ),
      label: Text(
        _submitted
            ? 'Feedback Submitted'
            : _submitting
            ? 'Submitting...'
            : 'Submit Feedback',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _backButton() {
    return OutlinedButton.icon(
      onPressed:
          widget.onBackToHelpMe ?? () => Navigator.of(context).maybePop(),
      style: OutlinedButton.styleFrom(
        foregroundColor: forest,
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: green, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      ),
      icon: const Icon(Icons.home_outlined),
      label: const AppText(
        'Back to HelpMe',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
      ),
    );
  }
}
