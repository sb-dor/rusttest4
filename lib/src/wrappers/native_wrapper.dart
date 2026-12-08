import 'package:ffi/ffi.dart';

import 'package:rusttest4/src/bindings/simple.g.dart' as raw;

/// Удобная обёртка: снаружи обычные int и String, указатели спрятаны здесь.
abstract final class Simple {
  static int add(int a, int b) => raw.native_add(a, b);

  static String greet(String name) {
    final namePtr = name.toNativeUtf8();
    final resultPtr = raw.native_greet(namePtr.cast());
    try {
      return resultPtr.cast<Utf8>().toDartString();
    } finally {
      raw.native_free_string(
        resultPtr,
      ); // строку выделил Rust — освобождает Rust
      calloc.free(namePtr); // строку выделил Dart — освобождает Dart
    }
  }
}
