import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

/// Запускается сам при flutter run / flutter build / flutter test.
/// Собирает native/ через cargo под нужную платформу и отдаёт библиотеку Flutter.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;

    final code = input.config.code;
    final nativeDir = input.packageRoot.resolve('native/');
    final targetDir = input.outputDirectoryShared.resolve('cargo/');
    final rustTarget = _rustTarget(code);

    final result = await Process.run(
      'cargo',
      [
        'build',
        '--release',
        '--target', rustTarget,
        '--target-dir', targetDir.toFilePath(),
      ],
      workingDirectory: nativeDir.toFilePath(),
      environment: _cargoEnvironment(code, rustTarget),
    );
    if (result.exitCode != 0) {
      throw Exception('cargo build failed:\n${result.stdout}\n${result.stderr}');
    }

    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        // = путь файла привязок внутри lib/, поэтому @DefaultAsset не нужен.
        name: 'native',
        linkMode: DynamicLoadingBundled(),
        file: targetDir.resolve(
          '$rustTarget/release/${code.targetOS.dylibFileName('native')}',
        ),
      ),
    );

    // Пересобирать, когда меняются эти файлы.
    output.dependencies.addAll([
      nativeDir.resolve('Cargo.toml'),
      nativeDir.resolve('build.rs'),
      ...Directory.fromUri(nativeDir.resolve('src/'))
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.rs'))
          .map((f) => f.uri),
    ]);
  });
}

String _rustTarget(CodeConfig code) {
  final os = code.targetOS;
  final arch = code.targetArchitecture;
  if (os == OS.android) {
    if (arch == Architecture.arm64) return 'aarch64-linux-android';
    if (arch == Architecture.arm) return 'armv7-linux-androideabi';
    if (arch == Architecture.x64) return 'x86_64-linux-android';
  }
  if (os == OS.iOS) {
    final simulator = code.iOS.targetSdk == IOSSdk.iPhoneSimulator;
    if (arch == Architecture.arm64) {
      return simulator ? 'aarch64-apple-ios-sim' : 'aarch64-apple-ios';
    }
    if (arch == Architecture.x64) return 'x86_64-apple-ios';
  }
  if (os == OS.macOS) {
    if (arch == Architecture.arm64) return 'aarch64-apple-darwin';
    if (arch == Architecture.x64) return 'x86_64-apple-darwin';
  }
  if (os == OS.windows) {
    if (arch == Architecture.x64) return 'x86_64-pc-windows-msvc';
    if (arch == Architecture.arm64) return 'aarch64-pc-windows-msvc';
  }
  if (os == OS.linux) {
    if (arch == Architecture.x64) return 'x86_64-unknown-linux-gnu';
    if (arch == Architecture.arm64) return 'aarch64-unknown-linux-gnu';
  }
  throw UnsupportedError('Rust target for $os $arch is not configured');
}

Map<String, String> _cargoEnvironment(CodeConfig code, String rustTarget) {
  final env = <String, String>{};
  switch (code.targetOS) {
    case OS.android:
      // Линкер из NDK, который Flutter уже нашёл.
      final key = 'CARGO_TARGET_${rustTarget.toUpperCase().replaceAll('-', '_')}_LINKER';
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