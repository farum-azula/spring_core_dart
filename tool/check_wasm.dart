// Every package compiles to WebAssembly (docs/dependencies.md,
// "WebAssembly"): for each package of framework/, writes a program importing
// every public library of the package (`lib/*.dart`) and compiles it with
// `dart compile wasm`; an import Wasm cannot have (`dart:html`, `dart:js`,
// `dart:js_util`, `package:js`, `dart:ffi` outside a conditional import, ...)
// fails it. What is not compiled is in [notCompiled], with the reason.
//
// The server's packages are compiled too: their modules are left out of a
// browser build (`ModulePlatform.native`), but an application that shares
// its code between a server and a Flutter web app lists them, and its
// generated file imports their auto-configuration libraries.
//
// What pub.dev shows of the platforms is another check:
// tool/pub_dev_tags.
//
//   dart run tool/check_wasm.dart                  # the Dart packages
//   dart run tool/check_wasm.dart spring_core_dart # some of them
//   dart run tool/check_wasm.dart --flutter        # the Flutter starters
//
// With --flutter (the Flutter SDK: CI runs it in the `flutter` job) it
// builds, for each app of [flutterApps], a program importing every public
// library of its Flutter starters with `flutter build web --wasm`. A Flutter
// starter that is in no app fails it.
//
// `dart:io` compiles to Wasm (its calls throw in a browser): code that
// needs it sits behind a conditional import or a platform check, which
// the docs' rule asks for and the tests of each package run.
import 'dart:io';

import 'package_dirs.dart';

/// The packages this does not compile, each with the reason. Every other
/// one is compiled, so a new package is checked without being listed.
const notCompiled = {
  'spring_boot_starter_feign':
      'frozen at its last release (tool/version.dart), replaced by '
      'spring_boot_starter_restclient',
};

/// The apps the Flutter starters are built in, with the starters each
/// imports.
const flutterApps = {
  'example/flutter_guide': [
    'spring_boot_starter_flutter',
    'spring_boot_starter_flutter_security',
  ],
  'example/seo_site': [
    'spring_boot_starter_flutter',
    'spring_boot_starter_flutter_navigation',
  ],
  // The Supabase starter in a Flutter app: its own client, the data,
  // RestClient and WebSocket starters under it.
  'example/supabase/app': [
    'spring_boot_starter_flutter',
    'spring_boot_starter_flutter_security',
    'spring_boot_starter_supabase',
  ],
  // The design starters, each in the theme showcase built on it: with
  // material_ui and cupertino_ui, which they bring.
  'example/themes/material': ['spring_boot_starter_flutter_material'],
  'example/themes/cupertino': ['spring_boot_starter_flutter_cupertino'],
  // The scene starter, with flutter_scene under it.
  'example/scene': ['spring_boot_starter_flutter_scene'],
  // The generative UI starter, with the AI starter and A2UI (antlr4,
  // video_player) under it.
  'example/ai_chat': ['spring_boot_starter_flutter_ai'],
  // The signals starter, with the data, cache and security packages.
  'tool/signals_checks': ['spring_boot_starter_flutter_signals'],
};

Future<void> main(List<String> args) async {
  final flutter = args.contains('--flutter');
  final chosen = [
    for (final arg in args)
      if (!arg.startsWith('--')) arg,
  ];
  final failures = <String>[];
  if (flutter) {
    final built = {for (final starters in flutterApps.values) ...starters};
    for (final package in _packages(flutter: true)) {
      if (!built.contains(package)) {
        stdout.writeln('✗ $package is in no app of flutterApps');
        failures.add(package);
      }
    }
    for (final MapEntry(key: app, value: packages) in flutterApps.entries) {
      if (!await _flutter(app, packages)) {
        failures.add(app);
      }
    }
  } else {
    for (final package in chosen.isEmpty ? _packages(flutter: false) : chosen) {
      if (!await _dart(package)) {
        failures.add(package);
      }
    }
  }
  if (failures.isNotEmpty) {
    stderr.writeln(
      'Not compiled to WebAssembly: ${failures.join(', ')} '
      '(docs/dependencies.md, "WebAssembly").',
    );
    exit(1);
  }
}

/// The packages to compile: with the Flutter SDK, or with Dart's alone.
Iterable<String> _packages({required bool flutter}) => packageDirs().entries
    .where((package) => !notCompiled.containsKey(package.key))
    .where((package) => _usesFlutter(package.value) == flutter)
    .map((package) => package.key);

bool _usesFlutter(String directory) =>
    File('$directory/pubspec.yaml').readAsStringSync().contains('sdk: flutter');

// `import 'package:p/x.dart' as _x;` for every public library of [package].
String _imports(String package) {
  final libraries =
      Directory('${packageDir(package)}/lib')
          .listSync()
          .whereType<File>()
          .map((file) => file.uri.pathSegments.last)
          .where((name) => name.endsWith('.dart'))
          .toList()
        ..sort();
  return [
    for (final (i, name) in libraries.indexed)
      "import 'package:$package/$name' as _${package}_$i;",
  ].join('\n');
}

Future<bool> _dart(String package) async {
  final dir = Directory('.dart_tool/wasm_check')..createSync(recursive: true);
  final entry = File('${dir.path}/$package.dart')
    ..writeAsStringSync(
      '// ignore_for_file: unused_import\n'
      '${_imports(package)}\n\nvoid main() {}\n',
    );
  final result = await Process.run('dart', [
    'compile',
    'wasm',
    entry.path,
    '-o',
    '${dir.path}/$package.wasm',
  ]);
  return _report(package, result);
}

Future<bool> _flutter(String app, List<String> packages) async {
  final dir = Directory('$app/.dart_tool/wasm_check')
    ..createSync(recursive: true);
  File('${dir.path}/main.dart').writeAsStringSync(
    '// ignore_for_file: unused_import\n'
    '${[for (final package in packages) _imports(package)].join('\n')}\n\n'
    'void main() {}\n',
  );
  final result = await Process.run('flutter', [
    'build',
    'web',
    '--wasm',
    '--no-pub',
    '-t',
    '.dart_tool/wasm_check/main.dart',
    '-o',
    '.dart_tool/wasm_check/build',
  ], workingDirectory: app);
  return _report('$app (${packages.join(', ')})', result);
}

bool _report(String what, ProcessResult result) {
  if (result.exitCode == 0) {
    stdout.writeln('✓ $what');
    return true;
  }
  stdout.writeln('✗ $what\n${result.stdout}${result.stderr}');
  return false;
}
