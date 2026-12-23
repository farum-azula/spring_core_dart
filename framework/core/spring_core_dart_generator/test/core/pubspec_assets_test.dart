// What a pubspec.yaml puts into a Flutter app, by the rules of Flutter's
// tool: files and folders under `assets:`, the variants of an image, fonts,
// shaders and deferred components, each entry read as a URI.
import 'package:spring_core_dart_generator/src/core/builder/pubspec_assets.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

PubspecAssets _assets(String flutter) =>
    PubspecAssets.of(loadYaml('name: app\nflutter:\n$flutter'));

PubspecAssets _entries(List<String> entries) => _assets(
  ['  assets:', for (final entry in entries) '    - $entry', ''].join('\n'),
);

void main() {
  test('a folder declares the files directly in it', () {
    final assets = _entries(['assets/images/']);
    expect(assets.declares('assets/images/logo.png'), isTrue);
    expect(assets.declares('assets/images/icons/star.png'), isFalse);
    expect(assets.declares('assets/logo.png'), isFalse);
  });

  test('a file entry declares the file and its variants', () {
    final assets = _entries(['assets/logo.png']);
    expect(assets.declares('assets/logo.png'), isTrue);
    expect(assets.declares('assets/2.0x/logo.png'), isTrue);
    expect(assets.declares('assets/2.0x/other.png'), isFalse);
    expect(assets.declares('assets/dark/logo.png'), isFalse);
    expect(assets.declaresFile('assets/logo.png'), isTrue);
    expect(assets.declaresFile('assets/2.0x/logo.png'), isFalse);
  });

  test("a folder declares its images' variants", () {
    final assets = _entries(['assets/images/']);
    for (final folder in ['2.0x', '3x', '1.5x']) {
      expect(
        assets.declares('assets/images/$folder/logo.png'),
        isTrue,
        reason: folder,
      );
    }
    expect(assets.declares('assets/images/x2/logo.png'), isFalse);
  });

  test('a path: entry is taken as written, a plain one is a URI', () {
    final assets = _entries([
      'path: assets/50%25/',
      'assets/my%20art/',
      './assets/art/a.png',
      'assets/x/../y/b.png',
    ]);
    expect(assets.declares('assets/50%25/a.png'), isTrue);
    expect(assets.declares('assets/my art/a.png'), isTrue);
    expect(assets.declares('assets/y/b.png'), isTrue);
  });

  test('a doubled slash of an entry is one', () {
    final assets = _entries(['assets//images/', 'path: assets//art/a.png']);
    expect(assets.declares('assets/images/bg.png'), isTrue);
    expect(assets.declares('assets/art/a.png'), isTrue);
  });

  test('fonts, shaders and deferred components are assets', () {
    final assets = _assets('''
  shaders:
    - shaders/ink.frag
  fonts:
    - family: Own
      fonts:
        - asset: fonts/Own.ttf
          weight: 700
  deferred-components:
    - name: art
      libraries: []
      assets:
        - assets/deferred/
''');
    expect(assets.declares('shaders/ink.frag'), isTrue);
    expect(assets.declares('fonts/Own.ttf'), isTrue);
    expect(assets.declares('assets/deferred/bg.png'), isTrue);
    expect(assets.declares('fonts/Other.ttf'), isFalse);
  });

  test('a folder of assets is declared by an entry in it', () {
    final assets = _entries(['assets/icons/star.png', 'assets/images/']);
    expect(assets.declaresBelow('assets/'), isTrue);
    expect(assets.declaresBelow('assets/icons/'), isTrue);
    expect(assets.declaresBelow('assets/images/'), isTrue);
    expect(assets.declaresBelow('assets/sounds/'), isFalse);
  });

  test('a pubspec without a flutter section, or of another shape, declares '
      'nothing', () {
    for (final yaml in [
      '',
      'name: app\n',
      'name: app\nflutter:\n',
      'name: app\nflutter: true\n',
      'name: app\nflutter:\n  assets: assets/\n',
      'name: app\nflutter:\n  assets:\n    - 1\n    - {flavors: [a]}\n',
      '- a list\n',
    ]) {
      final assets = PubspecAssets.of(loadYaml(yaml));
      expect(assets.declares('assets/a.png'), isFalse, reason: yaml);
    }
  });

  test('the entry to add for a file is its folder', () {
    expect(PubspecAssets.entryFor('assets/images/a.png'), 'assets/images/');
    expect(PubspecAssets.entryFor('logo.png'), 'logo.png');
    expect(PubspecAssets.entryFor('assets/images/'), 'assets/images/');
  });
}
