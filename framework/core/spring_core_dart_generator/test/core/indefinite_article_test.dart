import 'package:spring_core_dart_generator/src/core/builder/indefinite_article.dart';
import 'package:test/test.dart';

void main() {
  group('IndefiniteArticle.before', () {
    for (final (name, expected) in [
      ('int', 'an int'),
      ('AuditorAware', 'an AuditorAware'),
      ('Iterable<int>', 'an Iterable<int>'),
      ('Object', 'an Object'),
      ('String', 'a String'),
      ('DateTimeProvider', 'a DateTimeProvider'),
      ('Uri', 'a Uri'),
      ('Uint8List', 'a Uint8List'),
      ('UUID', 'a UUID'),
      ('Unmodifiable', 'an Unmodifiable'),
    ]) {
      test('$name: $expected', () {
        expect(IndefiniteArticle.before(name), expected);
      });
    }

    test('takes a Type as its name', () {
      expect(IndefiniteArticle.before(int), 'an int');
    });
  });
}
