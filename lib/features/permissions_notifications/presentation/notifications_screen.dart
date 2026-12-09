import 'package:flutter/material.dart';

import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../infrastructure/notifications_api_repository.dart';
import '../../../core/theme/solo_colors.dart';

/// N01 to N03: the notification inbox. Rows are generic ("You have a new
/// request"), never private content. Opening one marks it read and asks the
/// server whether its target is still available.
final class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.repository,
    this.onOpenTarget,
  });

  final NotificationsApiRepository repository;

  /// Called with the resolved target type (for example `ConnectionRequest`,
  /// `HelpOffer`) when the traveler opens an available notification.
  final void Function(String targetType, String? targetId)? onOpenTarget;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

final class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _unreadOnly = false;
  late final Loadable<NotificationPage> _page = Loadable(
    () => widget.repository.inbox(unreadOnly: _unreadOnly),
  );

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  Future<void> _open(NotificationItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      if (item.isUnread) await widget.repository.markRead(item.id);
      final target = await widget.repository.target(item.id);
      await _page.load();

      if (!mounted) return;
      if (!target.available) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'This is no longer available. It may have expired or been removed.',
            ),
          ),
        );
      } else if (widget.onOpenTarget != null) {
        navigator.pop();
        widget.onOpenTarget!(target.targetType, target.targetId);
      }
    } on Object catch (error) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(failureOf(error).userMessage)),
        );
      }
    }
  }

  Future<void> _readAll(NotificationPage page) async {
    final boundary = page.readAllBoundary;
    if (boundary == null) return;

    try {
      await widget.repository.markAllRead(boundary);
      await _page.load();
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failureOf(error).userMessage)));
      }
    }
  }

  IconData _icon(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('help')) return Icons.volunteer_activism_outlined;
    if (lower.contains('chat') || lower.contains('message')) {
      return Icons.chat_bubble_outline;
    }
    return Icons.people_outline;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Notification settings',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => NotificationPreferencesScreen(
                  repository: widget.repository,
                ),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: _page,
            builder: (context, _) {
              final page = _page.data;

              return TextButton(
                onPressed: page == null || page.unreadCount == 0
                    ? null
                    : () => _readAll(page),
                child: const Text('Read all'),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(SoloSpacing.sm),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('All')),
                  ButtonSegment(value: true, label: Text('Unread')),
                ],
                selected: {_unreadOnly},
                onSelectionChanged: (value) {
                  setState(() => _unreadOnly = value.first);
                  _page.load();
                },
              ),
            ),
            Expanded(
              child: LoadableView<NotificationPage>(
                source: _page,
                loadingMessage: 'Loading notifications...',
                isEmpty: (page) => page.items.isEmpty,
                emptyTitle: _unreadOnly
                    ? 'All caught up'
                    : 'No notifications yet',
                emptyMessage:
                    'Requests, messages and help updates will show up here.',
                builder: (context, page) => ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(SoloDimensions.screenPadding),
                  itemCount: page.items.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: SoloSpacing.xs),
                  itemBuilder: (context, index) {
                    final item = page.items[index];

                    return Card(
                      margin: EdgeInsets.zero,
                      color: item.isUnread ? SoloColors.surfaceMuted : null,
                      child: ListTile(
                        onTap: () => _open(item),
                        leading: Icon(
                          _icon(item.category),
                          color: SoloColors.brand,
                        ),
                        title: Text(
                          item.summary,
                          style: TextStyle(
                            fontWeight: item.isUnread
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                        subtitle: Text(_ago(item.createdAt)),
                        trailing: item.isUnread
                            ? const Icon(
                                Icons.circle,
                                size: 10,
                                color: SoloPalette.emerald,
                              )
                            : null,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _ago(DateTime value) {
    final difference = DateTime.now().difference(value);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes} min ago';
    if (difference.inDays < 1) return '${difference.inHours} h ago';
    return '${difference.inDays} d ago';
  }
}

/// NT-UC05: master and per-category alert preferences. Turning the master off
/// keeps the category choices; history stays visible either way.
final class NotificationPreferencesScreen extends StatefulWidget {
  const NotificationPreferencesScreen({super.key, required this.repository});

  final NotificationsApiRepository repository;

  @override
  State<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

final class _NotificationPreferencesScreenState
    extends State<NotificationPreferencesScreen> {
  late final Loadable<NotificationPreferences> _prefs = Loadable(
    widget.repository.preferences,
  );
  bool _saving = false;

  @override
  void dispose() {
    _prefs.dispose();
    super.dispose();
  }

  Future<void> _save(NotificationPreferences next) async {
    setState(() => _saving = true);

    try {
      _prefs.replace(await widget.repository.savePreferences(next));
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save. ${failureOf(error).userMessage}'),
          ),
        );
        await _prefs.load();
      }
    }

    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notification settings')),
      body: SafeArea(
        child: LoadableView<NotificationPreferences>(
          source: _prefs,
          builder: (context, prefs) => ListView(
            padding: const EdgeInsets.all(SoloDimensions.screenPadding),
            children: [
              SwitchListTile(
                title: const Text('Push notifications'),
                subtitle: const Text(
                  'Master switch. Your inbox history is kept even when this is off.',
                ),
                value: prefs.pushEnabled,
                onChanged: _saving
                    ? null
                    : (value) => _save(prefs.copyWith(pushEnabled: value)),
              ),
              const Divider(),
              SwitchListTile(
                title: const Text('Connection requests'),
                value: prefs.connectMePush,
                onChanged: _saving
                    ? null
                    : (value) => _save(prefs.copyWith(connectMePush: value)),
              ),
              SwitchListTile(
                title: const Text('Chat messages'),
                value: prefs.chatPush,
                onChanged: _saving
                    ? null
                    : (value) => _save(prefs.copyWith(chatPush: value)),
              ),
              SwitchListTile(
                title: const Text('HelpMe updates'),
                value: prefs.helpMePush,
                onChanged: _saving
                    ? null
                    : (value) => _save(prefs.copyWith(helpMePush: value)),
              ),
              Padding(
                padding: EdgeInsets.all(SoloSpacing.md),
                child: Text(
                  'Delivery to your phone also needs your device notification permission and a push service. Until that is set up, alerts appear in your inbox.',
                  style: TextStyle(fontSize: 12, color: SoloColors.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
