import 'dart:io';

import 'package:ffigen/ffigen.dart';

/// Запуск: dart run tool/ffigen.dart
/// 1) cbindgen: весь crate -> native/include/native.h (один заголовок)
/// 2) для каждого native/src/<файл>.rs ищем его `extern "C" fn`
///    и генерируем lib/src/bindings/<файл>.g.dart только с ними.
Future<void> main() async {
  final root = Platform.script.resolve('../');
  final nativeDir = root.resolve('native/');
  final header = nativeDir.resolve('include/native.h');
  final outDir = Directory.fromUri(root.resolve('lib/src/bindings/'));

  final cbindgen = Process.runSync('cbindgen', [
    '--config',
    'cbindgen.toml',
    '--output',
    'include/native.h',
  ], workingDirectory: nativeDir.toFilePath());
  if (cbindgen.exitCode != 0) {
    stderr.write(cbindgen.stderr);
    exit(cbindgen.exitCode);
  }

  // Старые .g.dart удаляем, чтобы не остались привязки от удалённых .rs.
  if (outDir.existsSync()) outDir.deleteSync(recursive: true);
  outDir.createSync(recursive: true);

  final fnName = RegExp(r'extern\s+"C"\s+fn\s+(\w+)');
  final rustFiles = Directory.fromUri(nativeDir.resolve('src/'))
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.rs'));

  for (final file in rustFiles) {
    final names = fnName
        .allMatches(file.readAsStringSync())
        .map((m) => m[1]!)
        .toSet();
    if (names.isEmpty) continue; // в файле нет FFI-функций

    final stem = file.uri.pathSegments.last.replaceAll('.rs', '');
    await FfiGenerator(
      input: Input(
        entryPoints: [header],
        include: (f) => f.path.endsWith('/native.h'),
      ),
      output: Output(
        dart: DartOutput(path: outDir.uri.resolve('$stem.g.dart')),
        // Все файлы ссылаются на ОДНУ библиотеку: тот же id, что в hook-е.
        style: const NativeExternalBindings(
          assetId: 'package:rusttest4/native',
        ),
      ),
      visitors: [
        Visitor(
          func: (node) => node.isIncluded = names.contains(node.originalName),
          typealias: (node) => node.isIncluded = TypealiasInclude.ifUsed,
        ),
      ],
    ).generate();
  }
}
