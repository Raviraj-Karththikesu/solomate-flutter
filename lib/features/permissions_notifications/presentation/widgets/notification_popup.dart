import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import '../../infrastructure/notifications_api_repository.dart';

/// A non-blocking, safe-area-aware foreground banner. Never shows private
/// chat text or location; the server supplies a generic event summary.
final class NotificationPopup extends StatelessWidget {
  const NotificationPopup({super.key, required this.item,
    required this.onOpen, required this.onDismiss});
  final NotificationItem item;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  static String heading(String category) => switch (category.toLowerCase()) {
    'help_me' => 'Help Me',
    'connect_me' => 'Connect Me',
    'chat' => 'Messages',
    _ => 'Notifications',
  };

  static IconData categoryIcon(String category) => switch (category.toLowerCase()) {
    'help_me' => Icons.volunteer_activism_outlined,
    'connect_me' => Icons.people_outline,
    'chat' => Icons.chat_bubble_outline,
    _ => Icons.notifications_none,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(
              elevation: 8,
              shadowColor: Colors.black26,
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: colors.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        DecoratedBox(
                          decoration: BoxDecoration(color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(12)),
                          child: Padding(padding: const EdgeInsets.all(10),
                            child: Icon(categoryIcon(item.category),
                              color: colors.onPrimaryContainer)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(heading(item.category), style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.primary, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            AppText(item.summary, style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface)),
                          ],
                        )),
                        IconButton(
                          tooltip: appText(context, 'Dismiss'),
                          onPressed: onDismiss, icon: const Icon(Icons.close),
                        ),
                      ]),
                      Align(alignment: Alignment.centerRight, child: TextButton(
                        onPressed: onOpen, child: const AppText('Open notifications'),
                      )),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
