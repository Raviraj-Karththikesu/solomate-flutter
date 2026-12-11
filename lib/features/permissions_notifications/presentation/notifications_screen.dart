import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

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
  Timer? _refreshTimer;
  bool _acting = false;
  bool _historyExpanded = false;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_acting && !_historyExpanded && !_page.isLoading &&
          ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _page.load();
      }
    });
  }
  late final Loadable<NotificationPage> _page = Loadable(
    () {
      _historyExpanded = false;
      return widget.repository.inbox(unreadOnly: _unreadOnly);
    },
  );

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _page.dispose();
    super.dispose();
  }

  Future<void> _open(NotificationItem item) async {
    if (_acting) return;
    setState(() => _acting = true);
    final messenger = SoloNotice.of(context);
    final navigator = Navigator.of(context);

    try {
      if (item.isUnread) await widget.repository.markRead(item.id);
      final target = await widget.repository.target(item.id);
      await _page.load();

      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (!target.available) {
        messenger.show(
          const NoticeMessage(kind: NoticeKind.warning, 
            content: AppText(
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
        messenger.show(
          NoticeMessage(kind: NoticeKind.error, content: Text(failureOf(error).userMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _readAll(NotificationPage page) async {
    final boundary = page.readAllBoundary;
    if (boundary == null || _acting) return;
    setState(() => _acting = true);

    try {
      await widget.repository.markAllRead(boundary);
      await _page.load();
    } on Object catch (error) {
      if (mounted) {
        SoloNotice.of(
          context,
        ).show(NoticeMessage(kind: NoticeKind.error, content: Text(failureOf(error).userMessage)));
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _loadMore(NotificationPage page) async {
    final cursor = page.nextCursor;
    if (cursor == null || _acting || _page.isLoading) return;
    final unreadOnly = _unreadOnly;
    setState(() => _acting = true);
    try {
      final next = await widget.repository.inbox(unreadOnly: unreadOnly, cursor: cursor);
      if (!mounted || _unreadOnly != unreadOnly || !identical(_page.data, page)) return;
      final rows = <String, NotificationItem>{
        for (final item in page.items) item.id: item,
        for (final item in next.items) item.id: item,
      };
      _historyExpanded = true;
      _page.replace(NotificationPage(items: rows.values.toList(), unreadCount: next.unreadCount,
        nextCursor: next.nextCursor, readAllBoundary: page.readAllBoundary));
    } on Object catch (error) {
      if (mounted) SoloNotice.of(context).show(
        NoticeMessage(kind: NoticeKind.error, content: Text(failureOf(error).userMessage)),
      );
    } finally {
      if (mounted) setState(() => _acting = false);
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
        title: const AppText('Notifications'),
        actions: [
          IconButton(
            tooltip: appText(context, 'Notification settings'),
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
                onPressed: _acting || page == null || page.unreadCount == 0
                    ? null
                    : () => _readAll(page),
                child: const AppText('Read all'),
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
                  ButtonSegment(value: false, label: AppText('All')),
                  ButtonSegment(value: true, label: AppText('Unread')),
                ],
                selected: {_unreadOnly},
                onSelectionChanged: (value) {
                  if (_acting) return;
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
                  itemCount: page.items.length + (page.nextCursor == null ? 0 : 1),
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: SoloSpacing.xs),
                  itemBuilder: (context, index) {
                    if (index == page.items.length) {
                      return Center(child: TextButton(
                        onPressed: _acting ? null : () => _loadMore(page),
                        child: const AppText('Load more'),
                      ));
                    }
                    final item = page.items[index];

                    return Card(
                      margin: EdgeInsets.zero,
                      color: item.isUnread ? Theme.of(context).colorScheme.primaryContainer : null,
                      child: ListTile(
                        onTap: _acting ? null : () => _open(item),
                        leading: Icon(
                          _icon(item.category),
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: AppText(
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
        SoloNotice.of(context).show(
          NoticeMessage(kind: NoticeKind.error, 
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
      appBar: AppBar(title: const AppText('Notification settings')),
      body: SafeArea(
        child: LoadableView<NotificationPreferences>(
          source: _prefs,
          builder: (context, prefs) => ListView(
            padding: const EdgeInsets.all(SoloDimensions.screenPadding),
            children: [
              SwitchListTile(
                title: const AppText('Notification alerts'),
                subtitle: const AppText(
                  'Control foreground alerts and push preferences. Inbox history is kept.',
                ),
                value: prefs.pushEnabled,
                onChanged: _saving
                    ? null
                    : (value) => _save(prefs.copyWith(pushEnabled: value)),
              ),
              const Divider(),
              SwitchListTile(
                title: const AppText('Connection requests'),
                value: prefs.connectMePush,
                onChanged: _saving
                    ? null
                    : (value) => _save(prefs.copyWith(connectMePush: value)),
              ),
              SwitchListTile(
                title: const AppText('Chat messages'),
                value: prefs.chatPush,
                onChanged: _saving
                    ? null
                    : (value) => _save(prefs.copyWith(chatPush: value)),
              ),
              SwitchListTile(
                title: const AppText('HelpMe updates'),
                value: prefs.helpMePush,
                onChanged: _saving
                    ? null
                    : (value) => _save(prefs.copyWith(helpMePush: value)),
              ),
              Padding(
                padding: EdgeInsets.all(SoloSpacing.md),
                child: AppText(
                  'In-app alerts work while SoloMate is open. Background delivery requires a configured push service and device permission.',
                  style: TextStyle(fontSize: 12, color: SoloPalette.mutedText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
