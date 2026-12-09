// Общий код для hook/build.dart и tool/build_native.dart.
// Приложение этот файл не импортирует.
import 'dart:convert';
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:crypto/crypto.dart';

/// Все платформы, под которые собирается Rust: имя папки в prebuilt → Rust-таргет.
const nativeTargets = <String, (OS, String)>{
  'android_arm64': (OS.android, 'aarch64-linux-android'),
  'android_armv7': (OS.android, 'armv7-linux-androideabi'),
  'android_x86_64': (OS.android, 'x86_64-linux-android'),
  'ios_arm64': (OS.iOS, 'aarch64-apple-ios'),
  'ios_sim_arm64': (OS.iOS, 'aarch64-apple-ios-sim'),
  'ios_sim_x86_64': (OS.iOS, 'x86_64-apple-ios'),
  'macos_arm64': (OS.macOS, 'aarch64-apple-darwin'),
  'macos_x86_64': (OS.macOS, 'x86_64-apple-darwin'),
  'windows_arm64': (OS.windows, 'aarch64-pc-windows-msvc'),
  'windows_x86_64': (OS.windows, 'x86_64-pc-windows-msvc'),
  'linux_arm64': (OS.linux, 'aarch64-unknown-linux-gnu'),
  'linux_x86_64': (OS.linux, 'x86_64-unknown-linux-gnu'),
};

/// Минимальные версии ОС для готовых бинарников. Не выше, чем в проекте:
/// ios/Runner.xcodeproj (IPHONEOS_DEPLOYMENT_TARGET) и
/// macos/Runner.xcodeproj (MACOSX_DEPLOYMENT_TARGET).
const iOSMinVersion = '15.0';
const macOSMinVersion = '12.0';
const androidMinApi = 24;

/// Имя таргета (ключ [nativeTargets]) для того, что сейчас собирает Flutter.
String targetName(CodeConfig code) {
  final os = code.targetOS;
  final arch = code.targetArchitecture;
  final archName = switch (arch) {
    Architecture.arm64 => 'arm64',
    Architecture.x64 => 'x86_64',
    Architecture.arm when os == OS.android => 'armv7',
    _ => throw UnsupportedError('Rust: архитектура $arch для $os не настроена'),
  };
  final simulator =
      os == OS.iOS && code.iOS.targetSdk == IOSSdk.iPhoneSimulator;
  final name = '${os.name.toLowerCase()}${simulator ? '_sim' : ''}_$archName';
  if (!nativeTargets.containsKey(name)) {
    throw UnsupportedError('Rust: таргет $name не настроен');
  }
  return name;
}

/// Имя файла библиотеки: libnative.so / libnative.dylib / native.dll.
String libraryFileName(OS os) => os.dylibFileName('native');

/// `cargo build --release --target <triple>`. Возвращает путь к библиотеке.
Future<File> cargoBuild({
  required Uri nativeDir,
  required String name,
  required Uri targetDir,
  Map<String, String> environment = const {},
}) async {
  final (os, triple) = nativeTargets[name]!;
  final result = await Process.run(
    'cargo',
    [
      'build',
      '--release',
      '--target',
      triple,
      '--target-dir',
      targetDir.toFilePath(),
    ],
    workingDirectory: nativeDir.toFilePath(),
    environment: environment,
  );
  if (result.exitCode != 0) {
    throw Exception(
      'cargo build ($name) failed:\n${result.stdout}\n${result.stderr}',
    );
  }
  return File.fromUri(
    targetDir.resolve('$triple/release/${libraryFileName(os)}'),
  );
}

/// Хеш исходников Rust. Записывается рядом с готовым бинарником:
/// если исходники поменялись, бинарник считается устаревшим.
String sourceHash(Uri nativeDir) {
  final root = Directory.fromUri(nativeDir).absolute.uri;
  final files = [
    File.fromUri(root.resolve('Cargo.toml')),
    File.fromUri(root.resolve('build.rs')),
    ...Directory.fromUri(root.resolve('src/'))
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.rs')),
  ].where((f) => f.existsSync()).toList();

  final skip = root.pathSegments.where((s) => s.isNotEmpty).length;
  final entries = [
    for (final f in files)
      (
        f.absolute.uri.pathSegments.skip(skip).join('/'),
        // \r убираем: git на Windows может поменять концы строк.
        f.readAsStringSync().replaceAll('\r', ''),
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  final text = entries.map((e) => '${e.$1}\n${e.$2}\n').join();
  return sha256.convert(utf8.encode(text)).toString();
}

String fileHash(File file) => sha256.convert(file.readAsBytesSync()).toString();

/// `native/prebuilt/<name>/`
Uri prebuiltDir(Uri nativeDir, String name) =>
    nativeDir.resolve('prebuilt/$name/');

/// Кладёт собранную библиотеку в `prebuilt/<name>/` и пишет `build.json`.
void savePrebuilt(Uri nativeDir, String name, File library) {
  final (os, _) = nativeTargets[name]!;
  final dir = Directory.fromUri(prebuiltDir(nativeDir, name))
    ..createSync(recursive: true);
  final copy = library.copySync(
    dir.uri.resolve(libraryFileName(os)).toFilePath(),
  );
  File.fromUri(dir.uri.resolve('build.json')).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({'source': sourceHash(nativeDir), 'sha256': fileHash(copy)})}\n',
  );
}

/// Готовая библиотека для [name]: файл или причина, почему его нельзя взять.
({File? file, String? problem}) findPrebuilt(Uri nativeDir, String name) {
  final (os, _) = nativeTargets[name]!;
  final dir = prebuiltDir(nativeDir, name);
  final file = File.fromUri(dir.resolve(libraryFileName(os)));
  final info = File.fromUri(dir.resolve('build.json'));
  if (!file.existsSync() || !info.existsSync()) {
    return (file: null, problem: 'нет native/prebuilt/$name/');
  }
  final json = jsonDecode(info.readAsStringSync()) as Map<String, Object?>;
  if (json['sha256'] != fileHash(file)) {
    // Файл подменён или повреждён: это ошибка, а не повод собрать заново.
    throw StateError('native/prebuilt/$name: sha256 не совпадает с build.json');
  }
  if (json['source'] != sourceHash(nativeDir)) {
    return (
      file: null,
      problem: 'native/prebuilt/$name устарел: Rust-код менялся',
    );
  }
  return (file: file, problem: null);
}
