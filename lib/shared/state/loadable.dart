import 'package:flutter/foundation.dart';

import '../../core/errors/api_failure.dart';

/// Converts any thrown object into an [ApiFailure] suitable for the UI.
ApiFailure failureOf(Object error) =>
    error is ApiFailure ? error : const ApiFailure(ApiErrorKind.transport);

/// One asynchronous value with loading / failure state. A stale response never
/// overwrites a newer request, and nothing is touched after [dispose].
final class Loadable<T> extends ChangeNotifier {
  Loadable(this._loader);

  final Future<T> Function() _loader;

  T? _data;
  ApiFailure? _failure;
  bool _loading = false;
  bool _disposed = false;
  int _generation = 0;

  T? get data => _data;
  ApiFailure? get failure => _failure;
  bool get isLoading => _loading;
  bool get hasData => _data != null;

  Future<void> load() async {
    if (_disposed) return;
    final generation = ++_generation;
    _loading = true;
    _failure = null;
    notifyListeners();

    try {
      final result = await _loader();
      if (_disposed || generation != _generation) return;
      _data = result;
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      _failure = failureOf(error);
    }

    _loading = false;
    notifyListeners();
  }

  /// Replaces the value without a request (after a local mutation).
  void replace(T value) {
    if (_disposed) return;
    _data = value;
    _failure = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
