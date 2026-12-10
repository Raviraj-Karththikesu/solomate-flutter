import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/theme/solo_colors.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../shared/widgets/api_image.dart';

/// A country flag emoji from an ISO code or a country name we know. Unknown
/// values return an empty string rather than a guess.
String flagFor(String? country) {
  if (country == null) return '';
  final value = country.trim();

  const names = {
    'sri lanka': 'LK',
    'india': 'IN',
    'united kingdom': 'GB',
    'united states': 'US',
    'australia': 'AU',
    'canada': 'CA',
    'germany': 'DE',
    'france': 'FR',
    'japan': 'JP',
    'singapore': 'SG',
    'malaysia': 'MY',
    'netherlands': 'NL',
    'new zealand': 'NZ',
    'united arab emirates': 'AE',
  };

  final code = value.length == 2
      ? value.toUpperCase()
      : names[value.toLowerCase()];
  if (code == null || code.length != 2) return '';

  const base = 0x1F1E6 - 0x41;
  return String.fromCharCodes(code.codeUnits.map((unit) => base + unit));
}

/// Profile photos are not stored yet, so travelers get a coloured initial that
/// is stable per name.
final class TravelerAvatar extends StatelessWidget {
  const TravelerAvatar({
    super.key,
    required this.name,
    this.radius = 26,
    this.userId,
  });

  /// When set, the traveler's profile photo is shown over the initial.
  final String? userId;

  final String name;
  final double radius;

  static const _colors = [
    Color(0xFF159447),
    Color(0xFF2A6FDB),
    Color(0xFFE76F51),
    Color(0xFF8E44AD),
    Color(0xFFE9A200),
    Color(0xFF0E7C86),
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final color =
        _colors[trimmed.codeUnits.fold<int>(0, (a, b) => a + b) %
            _colors.length];
    final image = userId == null
        ? null
        : apiImage("/api/v1/users/$userId/photo");

    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, _) {},
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.85,
        ),
      ),
    );
  }
}

/// Journey step 3: "Send Connection Request?". Returns true to send.
Future<bool> showSendRequestDialog(BuildContext context, String name) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: SoloColors.surfaceMuted,
              child: Icon(Icons.send, size: 32, color: Color(0xFF159447)),
            ),
            const SizedBox(height: 16),
            const AppText(
              'Send Connection Request?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Do you want to send a connection request to $name? '
              'You can chat only after they accept.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TravelerAvatar(name: name, radius: 22),
                const SizedBox(width: 10),
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('send_request_confirm'),
                onPressed: () => Navigator.pop(dialogContext, true),
                icon: const Icon(Icons.send, size: 18),
                label: const AppText('Send Request'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('send_request_cancel'),
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const AppText('Cancel'),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  return result == true;
}

/// Journey step 4: "Connection Request Sent!" with the three-step progress.
Future<void> showRequestSentDialog(BuildContext context, String name) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: SoloColors.surfaceMuted,
              child: Icon(Icons.check, size: 36, color: Color(0xFF159447)),
            ),
            const SizedBox(height: 16),
            const AppText(
              'Connection Request Sent!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Your request to connect with $name has been sent successfully.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const _Steps(active: 1),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SoloColors.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "We'll notify you once $name responds to your request.",
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('request_sent_back'),
                onPressed: () => Navigator.pop(dialogContext),
                child: const AppText('Back to Connect Me'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Journey step 6: "Connection Request Accepted!". Returns true for Start Chat.
Future<bool> showAcceptedDialog(BuildContext context, String name) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const TravelerAvatar(name: 'You', radius: 28),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.groups, color: Color(0xFF159447)),
                ),
                TravelerAvatar(name: name, radius: 28),
              ],
            ),
            const SizedBox(height: 16),
            const AppText(
              'Connection Request Accepted!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'You are now connected with $name. You can start chatting.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('accepted_start_chat'),
                onPressed: () => Navigator.pop(dialogContext, true),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const AppText('Start Chat'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('accepted_later'),
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const AppText('Not now'),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  return result == true;
}

final class _Steps extends StatelessWidget {
  const _Steps({required this.active});

  /// 0 = Request Sent, 1 = Pending Response, 2 = Connected.
  final int active;

  @override
  Widget build(BuildContext context) {
    const labels = ['Request Sent', 'Pending Response', 'Connected'];

    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                color: i <= active
                    ? const Color(0xFF159447)
                    : SoloColors.border,
              ),
            ),
          Column(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: i <= active
                    ? const Color(0xFF159447)
                    : SoloColors.border,
                child: Icon(
                  i < active ? Icons.check : Icons.circle,
                  size: i < active ? 14 : 8,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 64,
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
