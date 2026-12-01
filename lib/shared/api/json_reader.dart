import '../../core/errors/api_failure.dart';

/// Defensive readers for backend JSON. Every reader throws
/// `ApiFailure(invalidResponse)` instead of leaking a cast error to the UI.
abstract final class Json {
  static ApiFailure get _invalid =>
      const ApiFailure(ApiErrorKind.invalidResponse);

  static Map<String, Object?> map(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }

    throw _invalid;
  }

  static List<Object?> list(Object? value) {
    if (value is List<Object?>) {
      return value;
    }

    throw _invalid;
  }

  static List<T> listOf<T>(
    Object? value,
    T Function(Map<String, Object?>) parse,
  ) => list(value).map((item) => parse(map(item))).toList(growable: false);

  static String string(Map<String, Object?> json, String key) {
    final value = json[key];

    if (value is String) {
      return value;
    }

    throw _invalid;
  }

  static String? stringOrNull(Map<String, Object?> json, String key) {
    final value = json[key];

    return value is String ? value : null;
  }

  static String text(Map<String, Object?> json, String key) =>
      stringOrNull(json, key) ?? '';

  static int integer(
    Map<String, Object?> json,
    String key, {
    int fallback = 0,
  }) {
    final value = json[key];

    return value is num ? value.toInt() : fallback;
  }

  static int? integerOrNull(Map<String, Object?> json, String key) {
    final value = json[key];

    return value is num ? value.toInt() : null;
  }

  static double? number(Map<String, Object?> json, String key) {
    final value = json[key];

    return value is num ? value.toDouble() : null;
  }

  static bool boolean(
    Map<String, Object?> json,
    String key, {
    bool fallback = false,
  }) {
    final value = json[key];

    return value is bool ? value : fallback;
  }

  static DateTime? date(Map<String, Object?> json, String key) {
    final value = json[key];

    return value is String ? DateTime.tryParse(value) : null;
  }

  static List<String> strings(Map<String, Object?> json, String key) {
    final value = json[key];

    return value is List<Object?>
        ? value.whereType<String>().toList(growable: false)
        : const <String>[];
  }
}
