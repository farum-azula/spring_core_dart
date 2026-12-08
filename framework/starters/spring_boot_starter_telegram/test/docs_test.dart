// The docs/ folder holds what was read from Telegram's documentation, so
// it is not read again: every page is in the index, every page says when
// it was read, and every link between the pages leads to one that exists.
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

// The package's docs/, found from its library, wherever the tests run
// (the package's folder or the workspace's).
late final Directory _folder;

List<File> _pages() => [
  for (final entity in _folder.listSync())
    if (entity is File && entity.path.endsWith('.md')) entity,
];

String _name(File page) => page.uri.pathSegments.last;

void main() {
  setUpAll(() async {
    final library = await Isolate.resolvePackageUri(
      Uri.parse('package:spring_boot_starter_telegram/'),
    );
    _folder = Directory.fromUri(library!.resolve('../docs/'));
  });

  test('the index lists every page', () {
    final index = File.fromUri(_folder.uri.resolve('README.md'))
        .readAsStringSync();
    for (final page in _pages()) {
      if (_name(page) == 'README.md') continue;
      expect(index, contains('(${_name(page)})'), reason: _name(page));
    }
  });

  test("every page of Telegram's side says when it was read", () {
    for (final page in _pages()) {
      if (_name(page) == 'README.md' ||
          _name(page) == 'design.md' ||
          _name(page) == 'architecture.md' ||
          _name(page).startsWith('spec')) {
        continue;
      }
      expect(
        page.readAsStringSync(),
        matches(RegExp(r'(Read|Searched) on \d{1,2} \w+ 20\d\d')),
        reason: _name(page),
      );
    }
  });

  test('every link between the pages leads to a page', () {
    final names = {for (final page in _pages()) _name(page)};
    final link = RegExp(r'\]\(([\w-]+\.md)\)');
    for (final page in _pages()) {
      for (final match in link.allMatches(page.readAsStringSync())) {
        expect(
          names,
          contains(match[1]),
          reason: '${_name(page)}: ${match[0]}',
        );
      }
    }
  });
}
