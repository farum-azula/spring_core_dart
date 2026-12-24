// tool/trailing_commas.dart: where it adds a comma, and that the packages
// written in the framework's style (docs/framework-style.md) lack none.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../styled_packages.dart';
import '../trailing_commas.dart';

void main() {
  final root = p.dirname(p.dirname(p.dirname(Platform.script.toFilePath())));
  // The repository: the working directory when the tests run from it.
  final base = Directory('tool').existsSync() ? '.' : root;

  group('withTrailingCommas', () {
    test('three arguments end with a comma', () {
      expect(
        withTrailingCommas('final x = f(a, b, c);\n'),
        'final x = f(a, b, c,);\n',
      );
    });

    test('two are left alone', () {
      const source = 'final x = f(a, b);\n';
      expect(withTrailingCommas(source), source);
    });

    test('a list that has its comma is left alone', () {
      const source = 'final x = f(\n  a,\n  b,\n  c,\n);\n';
      expect(withTrailingCommas(source), source);
    });

    test('parameters, also those of a primary constructor', () {
      expect(
        withTrailingCommas(
          'void f(int a, int b, {int? c}) {}\n'
          'final class Point(final int x, final int y, final int z);\n',
        ),
        'void f(int a, int b, {int? c,}) {}\n'
        'final class Point(final int x, final int y, final int z,);\n',
      );
    });

    test('the elements of a list, a set, a map and a record', () {
      expect(
        withTrailingCommas(
          'final list = [1, 2, 3];\n'
          'final set = {1, 2, 3};\n'
          "final map = {'a': 1, 'b': 2, 'c': 3};\n"
          'final record = (1, 2, third: 3);\n',
        ),
        'final list = [1, 2, 3,];\n'
        'final set = {1, 2, 3,};\n'
        "final map = {'a': 1, 'b': 2, 'c': 3,};\n"
        'final record = (1, 2, third: 3,);\n',
      );
    });

    test('a list inside another: each by its own length', () {
      expect(
        withTrailingCommas('final x = f(a, g(1, 2, 3));\n'),
        'final x = f(a, g(1, 2, 3,));\n',
      );
    });

    test('a list inside a string interpolation is left alone', () {
      const source = r"final x = '${f(a, b, c)}';";
      expect(withTrailingCommas(source), source);
    });

    test('a file that does not parse is left as it is', () {
      const source = 'final x = f(a, b, c;\n';
      expect(withTrailingCommas(source), source);
    });
  });

  test('a package is in the style when it includes the style file', () {
    final packages = styledPackageDirs(root: base);
    expect(packages, contains('framework/core/spring_messaging_core'));
    for (final package in packages) {
      final options = File(p.join(base, package, 'analysis_options.yaml'));
      expect(options.readAsStringSync(), contains(frameworkStyle));
    }
  });

  test('the packages in the style lack no trailing comma', () {
    final lacking = [
      for (final file in styledSources(root: base))
        if (withTrailingCommas(file.readAsStringSync()) !=
            file.readAsStringSync())
          p.relative(file.path, from: base),
    ];
    expect(
      lacking,
      isEmpty,
      reason:
          'Run `dart run tool/trailing_commas.dart`, then `dart format`: '
          'a list of $itemsNeedingComma or more ends with a comma.',
    );
  });
}
