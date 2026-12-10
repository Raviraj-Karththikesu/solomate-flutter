import 'dart:async';

import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

/// Local feedback is not a persisted notification. Only the server can confirm
/// an operation; callers choose success after their awaited operation returns.
enum NoticeKind { success, error, warning, info }

final class NoticeAction {
  const NoticeAction({required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;
}

final class NoticeMessage {
  const NoticeMessage({
    required this.content,
    this.kind = NoticeKind.info,
    this.title,
    this.action,
  });
  final Widget content;
  final NoticeKind kind;
  final String? title;
  final NoticeAction? action;

  String get heading =>
      title ??
      (switch (kind) {
        NoticeKind.success => 'Success',
        NoticeKind.error => 'Error',
        NoticeKind.warning => 'Warning',
        NoticeKind.info => 'Information',
      });

  Duration get duration => Duration(
    seconds: action != null
        ? 10
        : kind == NoticeKind.error || kind == NoticeKind.warning
        ? 7
        : 5,
  );

  String? get dedupeKey {
    final message = content;
    if (message is! Text || message.data == null || action != null) return null;
    return '${kind.name}:$heading:${message.data}';
  }
}

/// A context-based facade: the app-wide host survives navigation, so feedback
/// is still visible after replacing or popping a route. Standalone feature
/// previews/tests without the host retain their original Material feedback.
final class SoloNotice {
  const SoloNotice._(this._host, this._fallback);
  final _SoloNoticeHostState? _host;
  final ScaffoldMessengerState? _fallback;

  static SoloNotice? maybeOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_NoticeScope>();
    return scope == null ? null : SoloNotice._(scope.state, null);
  }

  static SoloNotice of(BuildContext context) =>
      maybeOf(context) ??
      SoloNotice._(null, ScaffoldMessenger.maybeOf(context));

  void show(NoticeMessage message) {
    final host = _host;
    if (host != null) {
      host._enqueue(message);
      return;
    }
    final action = message.action;
    _fallback?.showSnackBar(
      SnackBar(
        content: message.content,
        duration: message.duration,
        action: action == null
            ? null
            : SnackBarAction(label: action.label, onPressed: action.onPressed),
      ),
    );
  }

  void hide() {
    _host?._dismissLocal();
    _fallback?.hideCurrentSnackBar();
  }

  void clear() {
    _host?._clear();
    _fallback?.clearSnackBars();
  }

  /// The shell still owns incoming event policy, session and expiry. A token
  /// prevents an old shell from dismissing another shell's banner.
  // Hide visual banners while live navigation is on screen, without changing
  // inbox polling, notification preferences or expiry timers.
  void suspendVisualAlerts(Object token) {
    final host = _host;
    if (host != null &&
        host.mounted &&
        host._visualAlertSuspensions.add(token)) {
      host._repaint();
    }
  }

  void resumeVisualAlerts(Object token) {
    final host = _host;
    if (host != null &&
        host.mounted &&
        host._visualAlertSuspensions.remove(token)) {
      host._repaint();
    }
  }

  void showIncoming(Object token, Widget popup) =>
      _host?._showIncoming(token, popup);
  void clearIncoming(Object token) => _host?._clearIncoming(token);
}

final class SoloNoticeHost extends StatefulWidget {
  const SoloNoticeHost({super.key, required this.child});
  final Widget child;

  @override
  State<SoloNoticeHost> createState() => _SoloNoticeHostState();
}

final class _NoticeScope extends InheritedWidget {
  const _NoticeScope({required this.state, required super.child});
  final _SoloNoticeHostState state;
  @override
  bool updateShouldNotify(_NoticeScope oldWidget) => oldWidget.state != state;
}

final class _SoloNoticeHostState extends State<SoloNoticeHost> {
  final _queue = <NoticeMessage>[];
  NoticeMessage? _active;
  Timer? _timer;
  Object? _incomingToken;
  Widget? _incoming;
  bool _frameQueued = false;
  final Set<Object> _visualAlertSuspensions = {};

  // Callbacks can originate during route teardown or a dependency update.
  // Rebuild only after that frame, not during another widget's build/dispose.
  void _repaint() {
    if (!mounted || _frameQueued) return;
    _frameQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _frameQueued = false;
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _enqueue(NoticeMessage notice) {
    if (!mounted) return;
    final key = notice.dedupeKey;
    if (key != null &&
        (_active?.dedupeKey == key ||
            _queue.any((item) => item.dedupeKey == key)))
      return;
    if (_queue.length >= 5) _queue.removeAt(0);
    _queue.add(notice);
    if (_active == null) _advance();
  }

  void _advance() {
    if (!mounted || _incoming != null) return;
    if (_active == null && _queue.isNotEmpty) _active = _queue.removeAt(0);
    _startTimer();
    _repaint();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = null;
    final notice = _active;
    if (notice == null || _incoming != null) return;
    if (notice.action != null &&
        MediaQuery.maybeOf(context)?.accessibleNavigation == true)
      return;
    _timer = Timer(notice.duration, () {
      if (mounted && identical(_active, notice)) _dismissLocal();
    });
  }

  void _dismissLocal() {
    if (!mounted) return;
    _timer?.cancel();
    _timer = null;
    _active = null;
    _advance();
    _repaint();
  }

  void _showIncoming(Object token, Widget popup) {
    if (!mounted) return;
    _timer?.cancel();
    _timer = null;
    _incomingToken = token;
    _incoming = popup;
    _repaint();
  }

  void _clearIncoming(Object token) {
    if (!mounted || !identical(_incomingToken, token)) return;
    _incomingToken = null;
    _incoming = null;
    _advance();
  }

  void _clear() {
    if (!mounted) return;
    _timer?.cancel();
    _timer = null;
    _active = null;
    _queue.clear();
    _incomingToken = null;
    _incoming = null;
    _repaint();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notice = _active;
    final action = notice?.action;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = switch (notice?.kind) {
      NoticeKind.success =>
        dark ? const Color(0xFF86E0A5) : const Color(0xFF167447),
      NoticeKind.error => theme.colorScheme.error,
      NoticeKind.warning =>
        dark ? const Color(0xFFFFCF78) : const Color(0xFF9A5700),
      _ => dark ? const Color(0xFF91CCFF) : const Color(0xFF1768A2),
    };
    final icon = switch (notice?.kind) {
      NoticeKind.success => Icons.check_circle_outline_rounded,
      NoticeKind.error => Icons.error_outline_rounded,
      NoticeKind.warning => Icons.warning_amber_rounded,
      _ => Icons.info_outline_rounded,
    };
    return _NoticeScope(
      state: this,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_visualAlertSuspensions.isEmpty && _incoming != null)
            Positioned(top: 0, left: 0, right: 0, child: _incoming!)
          else if (_visualAlertSuspensions.isEmpty && notice != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SoloNoticeCard(
                key: ObjectKey(notice),
                title: notice.heading,
                content: notice.content,
                accent: accent,
                icon: icon,
                duration:
                    action != null &&
                        MediaQuery.of(context).accessibleNavigation
                    ? null
                    : notice.duration,
                onDismiss: () {
                  if (identical(_active, notice)) _dismissLocal();
                },
                actionLabel: action?.label,
                onAction: action == null
                    ? null
                    : () {
                        if (!identical(_active, notice)) return;
                        _dismissLocal();
                        action.onPressed();
                      },
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared visual component for local success/error feedback and server inbox
/// events. The entire card is non-modal; only its own controls intercept taps.
final class SoloNoticeCard extends StatelessWidget {
  const SoloNoticeCard({
    super.key,
    required this.title,
    required this.content,
    required this.accent,
    required this.icon,
    required this.onDismiss,
    this.duration,
    this.actionLabel,
    this.onAction,
    this.onCardTap,
  });

  final String title;
  final Widget content;
  final Color accent;
  final IconData icon;
  final VoidCallback onDismiss;
  final Duration? duration;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onCardTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final media = MediaQuery.of(context);
    final wide = media.size.width >= 700;
    final reduceMotion = media.disableAnimations;
    final maxHeight = (media.size.height - media.padding.vertical - 76)
        .clamp(100.0, 340.0)
        .toDouble();
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: wide ? Alignment.topRight : Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            media.size.height < 420 ? 8 : 64,
            wide ? 24 : 12,
            0,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 440, maxHeight: maxHeight),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, -16 * (1 - value)),
                  child: child,
                ),
              ),
              child: Material(
                color: colors.surface,
                elevation: 10,
                shadowColor: Colors.black26,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onCardTap,
                  child: Semantics(
                    liveRegion: true,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  14,
                                  12,
                                  14,
                                ),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: accent.withAlpha(26),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(11),
                                    child: Icon(icon, color: accent, size: 24),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      AppText(
                                        title,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              color: accent,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      DefaultTextStyle.merge(
                                        style:
                                            (theme.textTheme.bodyMedium ??
                                                    const TextStyle())
                                                .copyWith(
                                                  color: colors.onSurface,
                                                  height: 1.35,
                                                ),
                                        child: content,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                key: const ValueKey('solo_notice_dismiss'),
                                onPressed: onDismiss,
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: colors.onSurfaceVariant,
                                  semanticLabel: appText(context, 'Dismiss'),
                                ),
                              ),
                            ],
                          ),
                          if (actionLabel != null && onAction != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton(
                                  onPressed: onAction,
                                  child: AppText(actionLabel!),
                                ),
                              ),
                            ),
                          if (duration != null && !reduceMotion)
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 1.0, end: 0.0),
                              duration: duration!,
                              builder: (context, value, _) =>
                                  LinearProgressIndicator(
                                    value: value,
                                    minHeight: 3,
                                    color: accent,
                                    backgroundColor: accent.withAlpha(25),
                                  ),
                            )
                          else
                            Container(height: 3, color: accent),
                        ],
                      ),
                    ),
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
