import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_colors.dart';

class HelpMeCancelSheet extends StatefulWidget {
  const HelpMeCancelSheet({super.key, this.previewMode = false});

  final bool previewMode;

  /// Shows the sheet and returns the reason the traveler confirmed, or null.
  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HelpMeCancelSheet(),
    );
  }

  static Future<bool?> showPreview(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HelpMeCancelSheet(previewMode: true),
    );
  }

  @override
  State<HelpMeCancelSheet> createState() => _HelpMeCancelSheetState();
}

class _HelpMeCancelSheetState extends State<HelpMeCancelSheet> {
  static Color get forest => SoloColors.brand;
  static const green = Color(0xFF008A14);
  static const cream = Color(0xFFFFFDF6);

  static const reasons = [
    'I changed my mind',
    'I no longer need help',
    'I found another solution',
    'The waiting time is too long',
    'I requested help by mistake',
    'Other',
  ];

  String? _selected;

  final _description = TextEditingController();

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  void _confirm() {
    if (widget.previewMode) {
      Navigator.of(context).pop(true);
      return;
    }

    final selected = _selected;
    if (selected == null) {
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.warning, content: Text('Choose a reason for cancelling.')),
      );
      return;
    }

    final note = _description.text.trim();
    Navigator.of(context).pop(note.isEmpty ? selected : '$selected: $note');
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Container(
        constraints: BoxConstraints(maxHeight: screenHeight * 0.90),
        decoration: BoxDecoration(
          color: SoloColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFBDBDBD),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                const SizedBox(height: 6),

                _banner(),

                const SizedBox(height: 5),

                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'If you no longer need assistance, '
                    'you can cancel this request. '
                    'No live cancellation or notification '
                    'will occur in preview mode.',
                    style: TextStyle(color: forest, fontSize: 14, height: 1.4),
                  ),
                ),

                const SizedBox(height: 8),

                AppText(
                  'Reason (Optional)',
                  style: TextStyle(
                    color: forest,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 4),

                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selected,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: green,
                  ),
                  decoration: _decoration('Select a reason'),
                  dropdownColor: Colors.white,
                  items: reasons.map((reason) {
                    return DropdownMenuItem<String>(
                      value: reason,
                      child: Text(
                        reason,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: forest, fontSize: 14),
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => _selected = value);
                  },
                ),

                const SizedBox(height: 8),

                AppText(
                  'Add a quick note (optional)',
                  style: TextStyle(
                    color: forest,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 4),

                TextField(
                  controller: _description,
                  maxLines: 2,
                  decoration: _decoration('Add a quick note (optional)...'),
                  style: TextStyle(color: forest, fontSize: 14),
                ),

                const SizedBox(height: 11),

                _buttons(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _banner() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: SizedBox(
        height: 112,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/help_me/illustrations/'
              'request_cancelled_traveler.webp',
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              filterQuality: FilterQuality.high,
            ),

            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFFF0F9D9),
                    Color(0xDDF2F9DD),
                    Color(0x20FFFFFF),
                    Color(0x00FFFFFF),
                  ],
                  stops: [0.0, 0.32, 0.68, 1.0],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFDDF5CE),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.event_busy_outlined,
                      color: green,
                      size: 24,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    'Change your mind?',
                    style: TextStyle(
                      color: forest,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Container(
                    width: 60,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFA9DC00),
                      borderRadius: BorderRadius.circular(10),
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

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF999999), fontSize: 13),
      filled: true,
      fillColor: cream,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFB9C0BA)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFB9C0BA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: green, width: 1.5),
      ),
    );
  }

  Widget _buttons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              foregroundColor: green,
              minimumSize: const Size.fromHeight(50),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              side: const BorderSide(color: green, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(17),
              ),
            ),
            child: const AppText(
              'Keep Request',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: FilledButton(
            onPressed: _confirm,
            style: FilledButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(17),
              ),
            ),
            child: const AppText(
              'Cancel Request',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }
}
