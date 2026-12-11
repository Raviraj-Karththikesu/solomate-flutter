import 'package:flutter/material.dart';

import '../../core/localization/app_language.dart';
import 'api_image.dart';

/// Secondary destinations; primary travel tabs remain in the bottom bar.
final class SoloHomeDrawer extends StatelessWidget {
  const SoloHomeDrawer({
    super.key,
    required this.name,
    this.photoUrl,
    required this.unread,
    required this.onProfile,
    required this.onSaved,
    required this.onPack,
    required this.onMessages,
    required this.onNotifications,
    required this.onSettings,
    required this.onSafety,
    required this.onSupport,
  });

  final String name;
  final String? photoUrl;
  final int unread;
  final VoidCallback onProfile, onSaved, onPack, onMessages, onNotifications,
      onSettings, onSafety, onSupport;

  void _select(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 16, 6),
    child: AppText(text, style: Theme.of(context).textTheme.labelMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w700,
    )),
  );

  Widget _item(BuildContext context, String id, IconData icon, String text,
      VoidCallback action, {int count = 0}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    child: ListTile(
      key: ValueKey('drawer_$id'),
      minVerticalPadding: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: AppText(text),
      trailing: count > 0
          ? Badge(label: Text(count > 99 ? '99+' : '$count'))
          : const Icon(Icons.chevron_right, size: 18),
      onTap: () => _select(context, action),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Drawer(
      key: const ValueKey('solo_home_drawer'),
      width: (MediaQuery.sizeOf(context).width * .86).clamp(0.0, 344.0).toDouble(),
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(
        right: Radius.circular(24),
      )),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 10, 8),
              child: Row(children: [
                Expanded(child: Text('SoloMate', style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800, color: scheme.primary,
                ))),
                IconButton(
                  tooltip: appText(context, 'Close menu'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ]),
            ),
            Expanded(child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                  child: Material(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      key: const ValueKey('drawer_profile'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _select(context, onProfile),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          SoloAvatar(name: name, photoUrl: photoUrl, radius: 25),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (name.trim().isNotEmpty)
                              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w800)),
                            AppText('My Profile', style: TextStyle(color: scheme.onPrimaryContainer)),
                          ])),
                          Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
                        ]),
                      ),
                    ),
                  ),
                ),
                _label(context, 'Travel tools'),
                _item(context, 'saved', Icons.bookmark_outline, 'Saved Places', onSaved),
                _item(context, 'pack', Icons.backpack_outlined, 'Pack Checker', onPack),
                _label(context, 'Messages'),
                _item(context, 'messages', Icons.chat_bubble_outline, 'Messages', onMessages),
                _item(context, 'notifications', Icons.notifications_none, 'Notifications', onNotifications, count: unread),
                const Divider(indent: 20, endIndent: 20),
                _label(context, 'Account and safety'),
                _item(context, 'settings', Icons.settings_outlined, 'Settings', onSettings),
                _item(context, 'safety', Icons.shield_outlined, 'Safety', onSafety),
                _item(context, 'support', Icons.headset_mic_outlined, 'Help & support', onSupport),
              ],
            )),
          ],
        ),
      ),
    );
  }
}
