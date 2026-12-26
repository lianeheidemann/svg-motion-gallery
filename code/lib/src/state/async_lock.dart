import 'dart:async';

/// Runs actions one at a time. An action starts right away when none is
/// running.
class AsyncLock {
  Completer<void>? _running;

  Future<T> run<T>(Future<T> Function() action) async {
    while (_running != null) {
      await _running!.future;
    }
    final running = _running = Completer<void>();
    try {
      return await action();
    } finally {
      _running = null;
      running.complete();
    }
  }
}
