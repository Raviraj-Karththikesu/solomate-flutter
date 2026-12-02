import 'package:flutter/material.dart';

/// Holds the traveler's appearance choice (Light, Dark or System) and notifies
/// the app root so the whole UI re-themes at once. The choice is persisted by
/// the Profile settings through the server preference; this object only applies it.
final class ThemeController extends ChangeNotifier {
  ThemeController([ThemeMode mode = ThemeMode.system]) : _mode = mode;

  ThemeMode _mode;

  ThemeMode get mode => _mode;

  /// The server stores `Light`, `Dark` or `System`.
  String get preferenceValue => switch (_mode) {
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
    ThemeMode.system => 'System',
  };

  static ThemeMode fromPreference(String? value) => switch (value) {
    'Light' => ThemeMode.light,
    'Dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  void setMode(ThemeMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
  }
}
