// One concept, one name: no package gives a class a second name with a
// public `typedef Other = SomeClass;`. Before 1.0 a renamed class is
// renamed outright (a **Breaking** line in the CHANGELOG), never kept
// under its old name; and a clash with another library's name (Flutter's
// `Size`) is solved by naming the class so that it does not clash, not by
// an alias in one package. A typedef with type arguments names a type of
// its own (`typedef SceneScreenPiece = ScenePiece<SceneScreenTarget>;`),
// and so does a function type; both are allowed, as is a private alias.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  final root = p.dirname(p.dirname(p.dirname(Platform.script.toFilePath())));
  final workspace = Directory('tool').existsSync() ? '.' : root;

  // `typedef Name = Class;`, `typedef Name = prefix.Class;` (or `Class?`),
  // over line breaks; `Name` is public.
  final alias = RegExp(
    r'^typedef\s+([A-Za-z]\w*)\s*=\s*((?:[A-Za-z_]\w*\s*\.\s*)?[A-Za-z_]\w*)'
    r'\s*\??\s*;',
    multiLine: true,
  );

  test('no public typedef in a lib/ is a second name of a class', () {
    final result = Process.runSync('git', const [
      'ls-files',
      '--cached',
      '--others',
      '--exclude-standard',
      'pubspec.yaml',
      '*/pubspec.yaml',
    ], workingDirectory: workspace);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final packages = [
      for (final path in '${result.stdout}'.split('\n'))
        if (path.isNotEmpty) p.join(workspace, p.dirname(path)),
    ];
    expect(packages, isNotEmpty);

    final found = <String>[];
    for (final package in packages) {
      final lib = Directory(p.join(package, 'lib'));
      if (!lib.existsSync()) {
        continue;
      }
      for (final file in lib.listSync(recursive: true).whereType<File>()) {
        final path = p.relative(file.path, from: workspace);
        if (!path.endsWith('.dart') || p.split(path).contains('spring_gen')) {
          continue;
        }
        for (final match in alias.allMatches(file.readAsStringSync())) {
          found.add('$path: typedef ${match[1]} = ${match[2]}');
        }
      }
    }
    expect(
      found,
      isEmpty,
      reason:
          'A class has one name: rename it (and its uses) instead of adding '
          'an alias, and list the rename as Breaking in the CHANGELOG.',
    );
  });
}
