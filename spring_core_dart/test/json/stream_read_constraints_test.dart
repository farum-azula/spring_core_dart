// Jackson's StreamReadConstraints and StreamWriteConstraints in
// ObjectMapper: a JSON text nested deeper than 500 levels (J2), with a
// number of more than 1000 digits (J1), or over another configured limit
// is refused before it is decoded; an object graph nested deeper than the
// write limit fails the write; SecretNames masks the credentials of a URL
// value.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

Matcher _refused(String message) => throwsA(
  isA<JsonMappingException>().having(
    (e) => e.message,
    'message',
    contains(message),
  ),
);

void main() {
  final mapper = ObjectMapper(introspector: Introspector());

  test('the defaults are those of Jackson 3 and Spring Boot 4.1', () {
    const read = StreamReadConstraints();
    expect(read.maxNestingDepth, 500);
    expect(read.maxDocumentLength, -1);
    expect(read.maxTokenCount, -1);
    expect(read.maxNumberLength, 1000);
    expect(read.maxStringLength, 100000000);
    expect(read.maxNameLength, 50000);
    expect(const StreamWriteConstraints().maxNestingDepth, 500);
    expect(mapper.streamReadConstraints, read);
    expect(mapper.rebuild().build().streamReadConstraints, read);
  });

  test('nesting deeper than 500 is refused (J2)', () {
    final deep = '${'[' * 501}${']' * 501}';
    expect(() => mapper.readValue<Object?>(deep), _refused('deeper than 500'));
    expect(
      () => mapper.readTree('${'{"a":' * 501}1${'}' * 501}'),
      throwsA(isA<JsonMappingException>()),
    );
    final fine = '${'[' * 500}${']' * 500}';
    expect(mapper.readValue<Object?>(fine), isA<List<Object?>>());
    expect(
      mapper.readValue<Object?>('["${'[' * 5000}"]'),
      ['[' * 5000],
      reason: 'brackets inside a string do not count',
    );
    expect(mapper.readValue<Object?>(r'["\"[[["]'), ['"[[[']);
  });

  test('a number of more than 1000 digits is refused (J1)', () {
    expect(
      () => mapper.readValue<Object?>('1' * 1001),
      _refused('more than 1000 digits'),
    );
    expect(
      () => mapper.readValue<BigInt>('"${'9' * 100000}"'),
      throwsA(isA<JsonMappingException>()),
    );
    expect(
      mapper.readValue<BigInt>('"${'9' * 1000}"'),
      BigInt.parse('9' * 1000),
    );
    expect(mapper.readValue<Object?>('"${'1' * 5000}"'), '1' * 5000);
  });

  group('configured read limits', () {
    ObjectMapper limited(StreamReadConstraints constraints) =>
        JsonMapper.builder()
            .introspector(Introspector())
            .streamReadConstraints(constraints)
            .build();

    test('the nesting depth', () {
      final strict = limited(const StreamReadConstraints(maxNestingDepth: 2));
      expect(strict.readValue<Object?>('[[1]]'), [
        [1],
      ]);
      expect(
        () => strict.readValue<Object?>('[[[1]]]'),
        _refused('deeper than 2'),
      );
    });

    test('the document length', () {
      final strict = limited(const StreamReadConstraints(maxDocumentLength: 8));
      expect(strict.readValue<Object?>('[1,2,3]'), [1, 2, 3]);
      expect(
        () => strict.readValue<Object?>('[1,2,3,4]'),
        _refused('longer than 8'),
      );
    });

    test('the token count', () {
      final strict = limited(const StreamReadConstraints(maxTokenCount: 5));
      // [ 1 2 3 ] and { "a" true }: five and four tokens.
      expect(strict.readValue<Object?>('[1, 2, 3]'), [1, 2, 3]);
      expect(strict.readValue<Object?>('{"a": true}'), {'a': true});
      expect(
        () => strict.readValue<Object?>('[1, -2.5e3, "x", null]'),
        _refused('more than 5 tokens'),
      );
    });

    test('the string and name lengths, escapes counting once', () {
      final strict = limited(
        const StreamReadConstraints(maxStringLength: 4, maxNameLength: 2),
      );
      expect(strict.readValue<Object?>(r'{"ab": "\u00e9xyz"}'), {
        'ab': 'éxyz',
      });
      expect(
        () => strict.readValue<Object?>('{"ab": "vwxyz"}'),
        _refused('a string of 5 characters'),
      );
      expect(
        () => strict.readValue<Object?>('{"abc" : "x"}'),
        _refused('a property name of 3 characters'),
      );
      expect(strict.readValue<Object?>('["abcd"]'), ['abcd']);
    });

    test('the number length', () {
      final strict = limited(const StreamReadConstraints(maxNumberLength: 3));
      expect(strict.readValue<Object?>('[123, 4.567]'), [123, 4.567]);
      expect(
        () => strict.readValue<Object?>('[1234]'),
        _refused('more than 3 digits'),
      );
    });
  });

  test('writing nests at most as deep as the write limit', () {
    final strict = JsonMapper.builder()
        .introspector(Introspector())
        .streamWriteConstraints(
          const StreamWriteConstraints(maxNestingDepth: 2),
        )
        .build();
    expect(
      strict.writeValueAsString([
        [1],
      ]),
      '[[1]]',
    );
    expect(
      () => strict.writeValueAsString({
        'a': [
          [1],
        ],
      }),
      throwsA(
        isA<JsonMappingException>()
            .having((e) => e.message, 'message', contains('deeper than 2'))
            .having((e) => e.path, 'path', 'a[0]'),
      ),
    );
    Object? nested = 1;
    for (var i = 0; i < 501; i++) {
      nested = [nested];
    }
    expect(
      () => mapper.writeValueAsString(nested),
      _refused('deeper than 500'),
    );
  });

  test('the credentials of a URL value are masked (S-03)', () {
    expect(
      SecretNames.maskedUrl('postgres://ada:pw@db:5432/x'),
      'postgres://ada:******@db:5432/x',
    );
    expect(
      SecretNames.maskedUrl('https://x.test/a?token=t&page=2'),
      'https://x.test/a?token=******&page=2',
    );
    expect(SecretNames.maskedUrl('https://x.test/a'), 'https://x.test/a');
    expect(SecretNames.maskedUrl('not a url'), 'not a url');
    expect(SecretNames.maskedUrl('ada:pw'), 'ada:pw');
  });
}
