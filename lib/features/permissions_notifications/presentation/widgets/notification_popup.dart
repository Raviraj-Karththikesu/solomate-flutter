import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:solomate_flutter/shared/widgets/solo_notice.dart';

import '../../infrastructure/notifications_api_repository.dart';
import '../../application/chat_alert_preview.dart';

/// Foreground notification: retain the generic server summary and authorized
/// inbox action, using the same card as local operation feedback.
final class NotificationPopup extends StatelessWidget {
  const NotificationPopup({
    super.key,
    required this.item,
    required this.onOpen,
    required this.onDismiss,
    this.actionLabel = 'Open notifications',
    this.chatPreview,
  });

  final NotificationItem item;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;
  final String actionLabel;
  final Future<ChatAlertPreview?>? chatPreview;

  static String heading(String category) => switch (category.toLowerCase()) {
    'help_me' => 'Help Me',
    'connect_me' => 'Connect Me',
    'chat' => 'Messages',
    _ => 'Notifications',
  };

  static IconData categoryIcon(String category) =>
      switch (category.toLowerCase()) {
        'help_me' => Icons.volunteer_activism_outlined,
        'connect_me' => Icons.people_outline,
        'chat' => Icons.chat_bubble_outline,
        _ => Icons.notifications_none,
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = switch (item.category.toLowerCase()) {
      'help_me' => colors.error,
      'chat' => colors.tertiary,
      _ => colors.primary,
    };
    return SoloNoticeCard(
      title: heading(item.category),
      content: chatPreview == null
          ? AppText(item.summary)
          : FutureBuilder<ChatAlertPreview?>(
              future: chatPreview,
              builder: (context, snapshot) {
                final preview = snapshot.data;
                if (preview == null) return AppText(item.summary);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      preview.sender,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      preview.isLabel
                          ? appText(context, preview.body)
                          : preview.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                );
              },
            ),
      accent: accent,
      icon: categoryIcon(item.category),
      duration: const Duration(seconds: 8),
      onDismiss: onDismiss,
      onCardTap: onOpen,
    );
  }
}
