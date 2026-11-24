import 'package:flutter/widgets.dart';

import 'session_store.dart';

final class SoloSessionScope extends InheritedNotifier<SessionStore> {
  const SoloSessionScope({
    super.key,
    required SessionStore session,
    required super.child,
  }) : super(notifier: session);

  static SessionStore of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SoloSessionScope>();

    if (scope == null || scope.notifier == null) {
      throw StateError('SoloMate session scope is unavailable.');
    }

    return scope.notifier!;
  }
}
