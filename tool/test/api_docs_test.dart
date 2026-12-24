// tool/api_docs.dart: which members it asks a doc comment of, and that the
// packages written in the framework's style (docs/framework-style.md) have
// them all.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../api_docs.dart';
import '../styled_packages.dart';

void main() {
  final root = p.dirname(p.dirname(p.dirname(Platform.script.toFilePath())));
  // The repository: the working directory when the tests run from it.
  final base = Directory('tool').existsSync() ? '.' : root;

  List<String> undocumentedIn(String source) => [
    for (final member in undocumentedMembers(source)) member.name,
  ];

  group('undocumentedMembers', () {
    test('a public type, function, variable and typedef of a library', () {
      expect(
        undocumentedIn(
          'final class Point();\n'
          'mixin Named {}\n'
          'enum Color() { red }\n'
          'extension Doubled on int {}\n'
          'typedef Callback = void Function();\n'
          'void run() {}\n'
          'const answer = 42;\n',
        ),
        [
          'Point',
          'Named',
          'Color',
          'Color.red',
          'Doubled',
          'Callback',
          'run',
          'answer',
        ],
      );
    });

    test('a documented member, and a private one, need nothing', () {
      expect(
        undocumentedIn(
          '/// A point.\n'
          'final class Point() {\n'
          '  /// Moves it.\n'
          '  void move() {}\n'
          '  void _reset() {}\n'
          '}\n'
          'final class _Hidden() {\n'
          '  void anything() {}\n'
          '}\n'
          'void _helper() {}\n',
        ),
        isEmpty,
      );
    });

    test('the class comment is that of its primary constructor', () {
      expect(
        undocumentedIn(
          '/// A point.\n'
          'final class const Point(int x) {\n'
          '  this : assert(x > 0);\n'
          '}\n',
        ),
        isEmpty,
      );
    });

    test('a field a primary constructor declares', () {
      expect(
        undocumentedIn(
          '/// A point.\n'
          'final class const Point(\n'
          '  /// Across.\n'
          '  final int x,\n'
          '  final int y,\n'
          '  final int _z,\n'
          '  @override final int order,\n'
          '  int scale, {\n'
          '  super.name,\n'
          '}) extends Named implements Ordered;\n',
        ),
        ['Point.y'],
      );
    });

    test('the methods, fields and other constructors of a type', () {
      expect(
        undocumentedIn(
          '/// A point.\n'
          'final class Point(final int _x) {\n'
          '  new origin() : this(0);\n'
          '  factory parse(String text) => Point(1);\n'
          '  final int doubled = _x * 2;\n'
          '  int get x => _x;\n'
          '  void move() {}\n'
          '}\n',
        ),
        [
          'Point.origin',
          'Point.parse',
          'Point.doubled',
          'Point.x',
          'Point.move',
        ],
      );
    });

    test('an unnamed constructor written in the body', () {
      expect(
        undocumentedIn(
          '/// The headers.\n'
          'final class Headers._() {\n'
          '  factory() => Headers._();\n'
          '}\n',
        ),
        ['the unnamed constructor of Headers'],
      );
    });

    test('a member that overrides is documented where it was declared', () {
      expect(
        undocumentedIn(
          '/// A point.\n'
          'final class Point() implements Shape {\n'
          '  @override\n'
          '  void draw() {}\n'
          '}\n',
        ),
        isEmpty,
      );
    });

    test('where the name is', () {
      final members = undocumentedMembers(
        '/// A point.\n'
        'final class Point() {\n'
        '  void move() {}\n'
        '}\n',
      );
      expect('${members.single}', '3:8: Point.move');
    });

    test('a file that does not parse reports nothing', () {
      expect(undocumentedIn('final class Point( {'), isEmpty);
    });
  });

  test('the packages in the style document every public member', () {
    final undocumented = [
      for (final file in styledSources(root: base, under: 'lib'))
        for (final member in undocumentedMembers(file.readAsStringSync()))
          '${p.relative(file.path, from: base)}:$member',
    ];
    expect(
      undocumented,
      isEmpty,
      reason: 'A public member has a doc comment (///).',
    );
  });
}
