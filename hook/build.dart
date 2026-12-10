import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:rusttest4/src/hook/native_build.dart';
import 'package:hooks/hooks.dart';

/// Запускается сам при flutter run / flutter build / flutter test.
///
/// Откуда берётся библиотека (`source` в pubspec.yaml, по умолчанию auto):
///   auto     — native/prebuilt/<таргет>/, если он есть и свежий; иначе cargo
///   prebuilt — только native/prebuilt/, без cargo (ошибка, если нет или устарел)
///   build    — всегда cargo
///
/// pubspec.yaml:
///   hooks:
///     user_defines:
///       rusttest4:
///         source: build
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;

    final code = input.config.code;
    final nativeDir = input.packageRoot.resolve('native/');
    final name = targetName(code);
    final source = input.userDefines['source'] as String? ?? 'auto';
    if (!const {'auto', 'prebuilt', 'build'}.contains(source)) {
      throw ArgumentError('source: $source — допустимо auto, prebuilt, build');
    }

    final prebuilt = source == 'build'
        ? (file: null, problem: null)
        : findPrebuilt(nativeDir, name);

    final File library;
    if (prebuilt.file != null) {
      library = prebuilt.file!;
    } else if (source == 'prebuilt') {
      throw StateError(
        '${prebuilt.problem}. Соберите: dart tool/build_native.dart $name',
      );
    } else {
      try {
        library = await cargoBuild(
          nativeDir: nativeDir,
          name: name,
          targetDir: input.outputDirectoryShared.resolve('cargo/'),
          environment: _cargoEnvironment(code, nativeTargets[name]!.$2),
        );
      } on ProcessException {
        // cargo не установлен.
        throw StateError(
          '${prebuilt.problem ?? 'source: build'}, а cargo не найден. '
          'Установите Rust (https://rustup.rs) или возьмите свежий native/prebuilt/.',
        );
      }
    }

    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: 'native',
        linkMode: DynamicLoadingBundled(),
        file: library.uri,
      ),
    );

    // Пересобирать, когда меняются эти файлы. Несуществующий файл hook-runner
    // считает «только что изменённым» и перезапускает hook при каждой сборке,
    // поэтому добавляем только то, что есть. Папку prebuilt/ создаём, чтобы
    // заметить, когда в ней появится новый таргет.
    final prebuiltRoot = Directory.fromUri(nativeDir.resolve('prebuilt/'))
      ..createSync(recursive: true);
    output.dependencies.addAll([
      prebuiltRoot.uri,
      nativeDir.resolve('Cargo.toml'),
      nativeDir.resolve('build.rs'),
      ...Directory.fromUri(nativeDir.resolve('src/'))
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.rs'))
          .map((f) => f.uri),
      if (Directory.fromUri(prebuiltDir(nativeDir, name)).existsSync())
        prebuiltDir(nativeDir, name),
      for (final f in ['build.json', libraryFileName(code.targetOS)])
        if (File.fromUri(prebuiltDir(nativeDir, name).resolve(f)).existsSync())
          prebuiltDir(nativeDir, name).resolve(f),
    ]);
  });
}

Map<String, String> _cargoEnvironment(CodeConfig code, String rustTarget) {
  final env = <String, String>{};
  switch (code.targetOS) {
    case OS.android:
      // Линкер из NDK, который Flutter уже нашёл.
      final key =
          'CARGO_TARGET_${rustTarget.toUpperCase().replaceAll('-', '_')}_LINKER';
      env[key] = _androidLinker(code, rustTarget);
    case OS.iOS:
      env['IPHONEOS_DEPLOYMENT_TARGET'] = _version(code.iOS.deploymentVersion);
    case OS.macOS:
      env['MACOSX_DEPLOYMENT_TARGET'] = _version(code.macOS.deploymentVersion);
    default:
  }
  return env;
}

String _androidLinker(CodeConfig code, String rustTarget) {
  final clang = code.cCompiler?.compiler;
  if (clang == null) throw StateError('Android NDK clang not found');
  final binDir = File.fromUri(clang).parent.path;
  final prefix = rustTarget == 'armv7-linux-androideabi'
      ? 'armv7a-linux-androideabi'
      : rustTarget;
  final api = code.android.targetNdkApi;
  final ext = Platform.isWindows ? '.cmd' : '';
  return '$binDir${Platform.pathSeparator}$prefix$api-clang$ext';
}

String _version(AppleVersion v) => '${v.major}.${v.minor}';
