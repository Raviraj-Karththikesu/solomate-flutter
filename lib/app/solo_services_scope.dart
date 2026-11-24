import 'package:flutter/widgets.dart';

import '../shared/services/solo_services.dart';

final class SoloServicesScope extends InheritedWidget {
  const SoloServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final SoloServices services;

  static SoloServices of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SoloServicesScope>();

    if (scope == null) {
      throw StateError('SoloMate service scope is unavailable.');
    }

    return scope.services;
  }

  @override
  bool updateShouldNotify(SoloServicesScope oldWidget) {
    return !identical(oldWidget.services, services);
  }
}
