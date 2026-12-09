import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:rusttest4/src/hook/native_build.dart';

/// Собирает Rust заранее и кладёт в native/prebuilt/<таргет>/.
///
///   dart tool/build_native.dart                     # всё, что можно на этой ОС
///   dart tool/build_native.dart macos_arm64 ios_arm64
///   dart tool/build_native.dart all                 # все 12 (нужны все ОС — это для CI)
///
/// Что где собирается:
///   macOS   → ios_*, macos_*        (+ android_*, если задан ANDROID_NDK_ROOT)
///   Linux   → linux_*, android_*    (android нужен ANDROID_NDK_ROOT)
///   Windows → windows_*
Future<void> main(List<String> args) async {
  final nativeDir = Platform.script.resolve('../native/');
  final names = switch (args) {
    [] => _hostTargets(),
    ['all'] => nativeTargets.keys.toList(),
    _ => args,
  };
  final unknown = names.where((n) => !nativeTargets.containsKey(n));
  if (unknown.isNotEmpty) {
    stderr.writeln('Неизвестные таргеты: ${unknown.join(', ')}');
    stderr.writeln('Известные: ${nativeTargets.keys.join(', ')}');
    exit(64);
  }

  for (final name in names) {
    final (os, triple) = nativeTargets[name]!;
    stdout.writeln('== $name ($triple)');
    final library = await cargoBuild(
      nativeDir: nativeDir,
      name: name,
      targetDir: nativeDir.resolve('target/'),
      environment: _environment(os, triple),
    );
    savePrebuilt(nativeDir, name, library);
    stdout.writeln('   -> native/prebuilt/$name/');
  }
}

List<String> _hostTargets() {
  final ndk = _ndkRoot() != null;
  bool forOs(OS os) =>
      (Platform.isMacOS && (os == OS.iOS || os == OS.macOS)) ||
      (Platform.isLinux && os == OS.linux) ||
      (Platform.isWindows && os == OS.windows) ||
      (ndk && os == OS.android);
  return [
    for (final MapEntry(key: name, value: (os, _)) in nativeTargets.entries)
      if (forOs(os)) name,
  ];
}

Map<String, String> _environment(OS os, String triple) {
  final linkerKey =
      'CARGO_TARGET_${triple.toUpperCase().replaceAll('-', '_')}_LINKER';
  switch (os) {
    case OS.iOS:
      return {'IPHONEOS_DEPLOYMENT_TARGET': iOSMinVersion};
    case OS.macOS:
      return {'MACOSX_DEPLOYMENT_TARGET': macOSMinVersion};
    case OS.android:
      return {linkerKey: _androidLinker(triple)};
    case OS.linux
        when triple.startsWith('aarch64') && Abi.current() != Abi.linuxArm64:
      // Кросс-сборка arm64 на x64: sudo apt-get install gcc-aarch64-linux-gnu
      return {linkerKey: 'aarch64-linux-gnu-gcc'};
    default:
      return {};
  }
}

String? _ndkRoot() =>
    Platform.environment['ANDROID_NDK_ROOT'] ??
    Platform.environment['ANDROID_NDK_HOME'];

String _androidLinker(String triple) {
  final ndk = _ndkRoot();
  if (ndk == null) {
    throw StateError('Для Android задайте ANDROID_NDK_ROOT (папка NDK)');
  }
  final host = Platform.isMacOS
      ? 'darwin-x86_64'
      : Platform.isWindows
      ? 'windows-x86_64'
      : 'linux-x86_64';
  final prefix = triple == 'armv7-linux-androideabi'
      ? 'armv7a-linux-androideabi'
      : triple;
  final ext = Platform.isWindows ? '.cmd' : '';
  return '$ndk/toolchains/llvm/prebuilt/$host/bin/$prefix$androidMinApi-clang$ext';
}
