import 'package:rusttest4/src/bindings/counter.g.dart' as raw;

/// Счётчик на стороне Rust. Снаружи обычные int.
abstract final class Counter {
  static int get value => raw.counter_value();
  static int add(int delta) => raw.counter_add_renamed(delta);
  static int reset() => raw.counter_reset();
}
