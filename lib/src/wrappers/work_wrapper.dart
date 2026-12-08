import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';

import 'package:rusttest4/src/bindings/work.g.dart' as raw;

abstract final class Work {
  /// Синхронно: текущий isolate (во Flutter это UI) ждёт, пока Rust считает.
  static int sumSync(int n, {int ms = 0}) => raw.work_sum(n, ms);

  /// Через Isolate.run: тот же синхронный вызов, но в отдельном isolate.
  static Future<int> sum(int n, {int ms = 0}) =>
      Isolate.run(() => raw.work_sum(n, ms));

  /// Через поток Rust: Rust сам запускает поток и шлёт прогресс в callback.
  static Future<int> sumWithProgress(
    int n, {
    int ms = 0,
    void Function(int percent)? onProgress,
  }) {
    final done = Completer<int>();
    late final NativeCallable<raw.WorkCallbackFunction> callback;
    callback = NativeCallable<raw.WorkCallbackFunction>.listener((
      int progress,
      int result,
    ) {
      onProgress?.call(progress);
      if (progress == 100) {
        callback.close(); // Rust больше не позовёт — закрываем
        done.complete(result);
      }
    });
    raw.work_sum_start(n, ms, callback.nativeFunction);
    return done.future;
  }
}
