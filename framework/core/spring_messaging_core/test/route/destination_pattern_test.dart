import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  Map<String, String>? match(
    String pattern,
    String destination, {
    String separator = '/',
  }) => DestinationPattern.parse(
    pattern,
    separator: separator,
  ).match(destination);

  test('text matches itself, and nothing else', () {
    expect(match('notes/all', 'notes/all'), isEmpty);
    expect(match('notes/all', 'notes/al'), isNull);
    expect(match('notes/all', 'notes/all/'), isNull);
    expect(match('notes/all', 'notes/all/new'), isNull);
  });

  test('a variable takes one segment, of a character or more', () {
    expect(match('notes/{id}', 'notes/12'), {'id': '12'});
    expect(match('notes/{id}', 'notes/'), isNull);
    expect(match('notes/{id}', 'notes/12/tags'), isNull);
    expect(match('notes/{id}/tags', 'notes/12/tagsx'), isNull);
    expect(
      match('notes/{id}/tags/{tag}', 'notes/12/tags/home'),
      {'id': '12', 'tag': 'home'},
    );
  });

  test('an expression narrows a variable, and stays within its segment', () {
    expect(match(r'notes/{id:\d+}', 'notes/12'), {'id': '12'});
    expect(match(r'notes/{id:\d+}', 'notes/twelve'), isNull);
    expect(match(r'notes/{id:\d+}', 'notes/12th'), isNull);
    expect(match('notes/{id:[a-z]{2,4}}', 'notes/abc'), {'id': 'abc'});
    expect(match('files/{path:.+}', 'files/a'), {'path': 'a'});
    expect(match('files/{path:.+}', 'files/a/b'), isNull);
  });

  test('text and variables share a segment', () {
    expect(match(r'note-{id:\d+}.json', 'note-12.json'), {'id': '12'});
    expect(match(r'note-{id:\d+}.json', 'note-12xjson'), isNull);
    expect(match('{year}-{month}', '2026-12'), {'year': '2026', 'month': '12'});
  });

  test('the rest takes what is left, separators included', () {
    expect(match('files/*', 'files/a/b.txt'), isEmpty);
    expect(match('files/*', 'files/'), isEmpty);
    expect(match('files/*', 'files'), isNull);
    expect(match('files/draft-*', 'files/draft-1/a'), isEmpty);
    expect(match('files/draft-*', 'files/final-1/a'), isNull);
    expect(match('files/{name}*', 'files/a.txt/b'), {'name': 'a.txt'});
  });

  test('segments are split by the separator given', () {
    expect(
      match(
        'delete:{id}',
        'delete:42',
        separator: ':',
      ),
      {'id': '42'},
    );
    expect(
      match(
        'delete:{id}',
        'delete:4:2',
        separator: ':',
      ),
      isNull,
    );
    expect(
      match(
        'a::{id}',
        'a::4:2',
        separator: '::',
      ),
      {'id': '4:2'},
    );
  });

  test('a variable beside text stops at a whole separator only', () {
    expect(
      match(
        'a::n{id}',
        'a::n4:2',
        separator: '::',
      ),
      {'id': '4:2'},
    );
    expect(
      match(
        'a::{id}*',
        'a::4:2::x',
        separator: '::',
      ),
      {'id': '4:2'},
    );
  });

  test('a pattern knows its variables and how literal it is', () {
    final pattern = DestinationPattern.parse('notes/{id}/tags/{tag:[a-z]+}');
    expect(pattern.variableNames, ['id', 'tag']);
    expect(pattern.literalLength, 'notes/'.length + '/tags/'.length);
    expect(pattern.isExact, isFalse);
    expect(DestinationPattern.parse('notes/all').isExact, isTrue);
    expect(DestinationPattern.parse('notes/*').isExact, isFalse);
    expect('$pattern', 'notes/{id}/tags/{tag:[a-z]+}');
  });

  test('the more text, the more specific; with as much, one destination, '
      'then an expression, then variables, then the rest', () {
    final patterns =
        [
            'notes/*',
            'notes/{id}',
            r'notes/{id:\d+}',
            'notes/',
            'notes/{id}/tags',
          ].map(DestinationPattern.parse).toList()
          ..sort((a, b) => b.specificity.compareTo(a.specificity));
    expect(
      patterns.map((pattern) => pattern.pattern),
      [
        'notes/{id}/tags',
        'notes/',
        r'notes/{id:\d+}',
        'notes/{id}',
        'notes/*',
      ],
    );
  });

  test('the shape of a pattern leaves out the names of its variables', () {
    String shapeOf(String pattern, {String separator = '/'}) =>
        DestinationPattern.parse(pattern, separator: separator).shape;

    expect(shapeOf('notes/{id}'), 'notes/{}');
    expect(shapeOf('notes/{note}'), 'notes/{}');
    expect(shapeOf(r'notes/{id:\d+}/tags/{tag}'), r'notes/{:\d+}/tags/{}');
    expect(shapeOf('notes/{id:[a-z]{2,4}}'), 'notes/{:[a-z]{2,4}}');
    expect(shapeOf('files/draft-*'), 'files/draft-*');
    expect(shapeOf('open::{id}', separator: '::'), 'open::{}');
    expect(shapeOf('notes/all'), 'notes/all');
  });

  test('a malformed pattern is refused with what is wrong and where', () {
    FormatException failureOf(String pattern) {
      try {
        DestinationPattern.parse(pattern);
      } on FormatException catch (exception) {
        return exception;
      }
      fail('$pattern was taken');
    }

    expect(failureOf('notes/{id').message, 'An unclosed {');
    expect(failureOf('notes/{id').offset, 6);
    expect(failureOf('a/*/b').message, '* is only allowed at the end');
    expect(failureOf('{1x}').message, 'Not a variable name: "1x"');
    expect(failureOf('{id}/{id}').message, 'The variable {id} twice');
    expect(
      () => DestinationPattern.parse('notes', separator: ''),
      throwsArgumentError,
    );
  });
}
