import 'dart:convert';

import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

void main() {
  group('MediaType.parse parameters, like Spring Framework 7.1', () {
    test('a parameter without a value is an error', () {
      for (final text in [
        'text/plain; flowed; charset=UTF-8',
        'text/plain;foo',
        'text/plain; foo =',
        'text/plain; foo= ; charset=UTF-8',
      ]) {
        expect(
          () => MediaType.parse(text),
          throwsA(
            isA<InvalidMediaTypeException>().having(
              (e) => e.reason,
              'reason',
              startsWith('missing value for parameter'),
            ),
          ),
          reason: text,
        );
      }
    });

    test('a value without a name is an error', () {
      expect(
        () => MediaType.parse('text/plain;=x'),
        throwsA(
          isA<InvalidMediaTypeException>().having(
            (e) => e.reason,
            'reason',
            "missing parameter name before '='",
          ),
        ),
      );
    });

    test('empty parameters are skipped', () {
      expect(MediaType.parse('text/plain;;charset=UTF-8;').parameters, {
        'charset': 'UTF-8',
      });
      expect(MediaType.parse('text/plain; ').parameters, isEmpty);
    });

    test('names are tokens, values tokens or quoted strings', () {
      expect(
        () => MediaType.parse('text/plain; a b=c'),
        throwsA(isA<InvalidMediaTypeException>()),
      );
      expect(
        () => MediaType.parse('text/plain; a=b c'),
        throwsA(isA<InvalidMediaTypeException>()),
      );
      expect(
        () => MediaType.parse('text/plain; a='),
        throwsA(isA<InvalidMediaTypeException>()),
      );
      expect(
        () => MediaType.parse('text/plain; =b'),
        throwsA(isA<InvalidMediaTypeException>()),
      );
      expect(MediaType.parse('text/plain; a="b c"').getParameter('a'), 'b c');
      expect(MediaType.parse("text/plain; a='b c'").getParameter('a'), 'b c');
      expect(MediaType.parse('text/plain; a="b;c"; d=e').parameters, {
        'a': '"b;c"',
        'd': 'e',
      });
    });

    test('charset must be a legal name, quoted or not', () {
      expect(MediaType.parse('text/plain; charset="utf-8"').charset, utf8);
      expect(MediaType.parse("text/plain; charset='latin1'").charset, latin1);
      // Legal but unknown to Dart: accepted, no Encoding.
      expect(MediaType.parse('text/plain; charset=windows-1252').charset, null);
      expect(
        () => MediaType.parse('text/plain; charset=@@'),
        throwsA(isA<InvalidMediaTypeException>()),
      );
      expect(
        () => MediaType.parse('text/plain; charset=""'),
        throwsA(isA<InvalidMediaTypeException>()),
      );
    });

    test('a name given twice (any case) is an error', () {
      for (final text in [
        'text/plain; Charset=latin1; charset=utf-8',
        'text/plain; a=1; a=1',
        'application/json; v=1; V=2',
      ]) {
        expect(
          () => MediaType.parse(text),
          throwsA(
            isA<InvalidMediaTypeException>().having(
              (e) => e.reason,
              'reason',
              startsWith('duplicate parameter'),
            ),
          ),
          reason: text,
        );
      }
      // The constructor keeps the last, as Spring's map does.
      expect(
        MediaType('text', 'plain', {
          'Charset': 'latin1',
          'charset': 'utf-8',
        }).parameters,
        {'charset': 'utf-8'},
      );
    });

    test('quoted and plain values are equal; a quoted pair is unescaped', () {
      expect(
        MediaType.parse('text/plain; a="b"'),
        MediaType.parse('text/plain; a=b'),
      );
      expect(
        MediaType.parse('text/plain; a="b"').hashCode,
        MediaType.parse('text/plain; a=b').hashCode,
      );
      expect(
        MediaType.parse(
          r'text/plain; spring="frame\"work"',
        ).getParameter('spring'),
        'frame"work',
      );
    });

    test('a text read again is the same object, multipart types are not', () {
      expect(
        identical(
          MediaType.parse('application/json;v=7'),
          MediaType.parse('application/json;v=7'),
        ),
        isTrue,
      );
      expect(
        identical(
          MediaType.parse('multipart/form-data; boundary=x1'),
          MediaType.parse('multipart/form-data; boundary=x1'),
        ),
        isFalse,
      );
      // An error is not kept: it is thrown every time.
      for (var i = 0; i < 2; i++) {
        expect(
          () => MediaType.parse('text/plain;foo'),
          throwsA(isA<InvalidMediaTypeException>()),
        );
      }
    });

    test('the constructor checks parameters too', () {
      expect(
        () => MediaType('text', 'plain', {'a b': 'c'}),
        throwsA(isA<InvalidMediaTypeException>()),
      );
      expect(
        () => MediaType('text', 'plain', {'q': '"2"'}),
        throwsA(isA<InvalidMediaTypeException>()),
      );
    });
  });

  group('HttpResponse.bodyText', () {
    List<int> latin(String text) => latin1.encode(text);

    test('decodes with the charset of the Content-Type', () {
      for (final contentType in [
        'text/plain; charset="ISO-8859-1"',
        "text/plain;charset='iso-8859-1'",
        'text/plain; CHARSET=Latin1',
        'text/plain; charset=l1',
      ]) {
        final response = HttpResponse(
          200,
          headers: HttpHeaders({'Content-Type': contentType}),
          body: latin('café'),
        );
        expect(response.bodyText, 'café', reason: contentType);
      }
    });

    test('UTF-8 by default, for unknown charsets and broken types', () {
      final bytes = utf8.encode('café');
      for (final contentType in [
        null,
        'text/plain',
        'text/plain; charset=windows-1252',
        'not a type',
      ]) {
        final response = HttpResponse(
          200,
          headers: HttpHeaders({'Content-Type': ?contentType}),
          body: bytes,
        );
        expect(response.bodyText, 'café', reason: contentType);
      }
    });

    test('US-ASCII replaces bytes above 127', () {
      final response = HttpResponse(
        200,
        headers: HttpHeaders({'Content-Type': 'text/plain; charset=us-ascii'}),
        body: [0x61, 0xe9],
      );
      expect(response.bodyText, 'a�');
    });
  });

  group('HttpResponse.decodeBody, for data', () {
    // {"name":"café"} written in ISO-8859-1.
    final latin = [...'{"name":"caf'.codeUnits, 0xE9, ...'"}'.codeUnits];

    Matcher notValid(String charset, {String? readAs}) => isA<FormatException>()
        .having(
          (e) => e.message,
          'message',
          allOf(
            startsWith('The body is not valid $charset (15 bytes'),
            readAs == null ? isNot(contains('read as')) : contains(readAs),
            isNot(contains('caf')),
          ),
        )
        .having((e) => e.source, 'source', isNull);

    test('refuses bytes that are not valid UTF-8', () {
      for (final contentType in [null, 'application/json', 'not a type']) {
        expect(
          () => HttpResponse.decodeBody(latin, contentType),
          throwsA(notValid('UTF-8')),
          reason: contentType,
        );
      }
      expect(
        () => HttpResponse.decodeBody(latin, null),
        throwsA(isA<FormatException>().having((e) => e.offset, 'offset', 13)),
      );
      expect(
        () => HttpResponse.decodeBody(utf8.encode('ééé').sublist(0, 5), null),
        throwsFormatException,
      );
    });

    test('reads the declared charset strictly', () {
      expect(
        HttpResponse.decodeBody(latin, 'application/json; charset=latin1'),
        '{"name":"café"}',
      );
      expect(
        () => HttpResponse.decodeBody(latin, 'text/plain; charset=us-ascii'),
        throwsA(notValid('US-ASCII')),
      );
      expect(
        () =>
            HttpResponse.decodeBody(latin, 'text/plain; charset=windows-1252'),
        throwsA(
          notValid(
            'UTF-8',
            readAs: 'its charset, windows-1252, is read as UTF-8',
          ),
        ),
      );
    });

    test('valid text of several bytes a character as it is', () {
      const text = 'café, naïve, 5 €, ½ → ¾, 🎉';
      expect(HttpResponse.decodeBody(utf8.encode(text), null), text);
      expect(
        HttpResponse.decodeBody(utf8.encode(text), 'text/plain; charset=UTF-8'),
        text,
      );
    });

    test('allowMalformed replaces them, as bodyText does', () {
      expect(
        HttpResponse.decodeBody(latin, null, allowMalformed: true),
        '{"name":"caf\u{FFFD}"}',
      );
      expect(
        HttpResponse(200, body: latin).bodyText,
        '{"name":"caf\u{FFFD}"}',
      );
    });
  });

  group('ServerHttpRequest.readBodyText', () {
    final latin = [...'{"name":"caf'.codeUnits, 0xE9, ...'"}'.codeUnits];

    MockServerHttpRequest post(List<int> body, [String? contentType]) =>
        MockServerHttpRequest(
          HttpMethod.post,
          '/people',
          headers: HttpHeaders({'Content-Type': ?contentType}),
        )..setBody(body);

    test('refuses bytes that are not valid in the charset', () async {
      await expectLater(
        post(latin, 'application/json').readBodyText(),
        throwsA(
          isA<FormatException>()
              .having(
                (e) => e.message,
                'message',
                allOf(
                  startsWith('The request body is not valid UTF-8 (15 bytes)'),
                  isNot(contains('caf')),
                ),
              )
              .having((e) => e.offset, 'offset', 13),
        ),
      );
      await expectLater(
        post(latin, 'text/plain; charset=us-ascii').readBodyText(),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            startsWith('The request body is not valid US-ASCII'),
          ),
        ),
      );
    });

    test('reads valid text and the charset it declares', () async {
      const text = 'café, 5 €, ½ → ¾, 🎉';
      expect(await post(utf8.encode(text)).readBodyText(), text);
      expect(
        await post(
          latin,
          'application/json; charset=ISO-8859-1',
        ).readBodyText(),
        '{"name":"café"}',
      );
    });
  });

  group('HttpHeaders', () {
    test('lastModified is lenient, date is strict', () {
      final headers = HttpHeaders({
        'Last-Modified': 'yesterday',
        'Date': 'yesterday',
      });
      expect(headers.lastModified, isNull);
      expect(() => headers.date, throwsArgumentError);
    });

    test('addAll, addHeaders, putAll, setAll, clear, size', () {
      final headers = HttpHeaders()
        ..addAll('X-Tag', ['a', 'b'])
        ..add('x-tag', 'c')
        ..set('Accept', 'text/plain');
      expect(headers.size, 2);
      expect(headers.getAll('X-TAG'), ['a', 'b', 'c']);

      headers.addHeaders(HttpHeaders({'Accept': 'application/json'}));
      expect(headers.getAll('accept'), ['text/plain', 'application/json']);

      headers.putAll(
        HttpHeaders.fromEntries([
          const MapEntry('x-tag', 'z'),
          const MapEntry('X-Tag', 'y'),
        ]),
      );
      expect(headers.getAll('X-Tag'), ['z', 'y']);
      expect(headers.getAll('Accept'), ['text/plain', 'application/json']);

      headers.setAll({'Accept': '*/*', 'X-New': '1'});
      expect(headers.getAll('Accept'), ['*/*']);
      expect(headers['x-new'], '1');
      expect(headers.size, 3);

      headers.clear();
      expect(headers.isEmpty, isTrue);
      expect(headers.size, 0);
    });

    test('containsHeaderValue', () {
      final headers = HttpHeaders()
        ..add('Vary', 'Accept')
        ..add('vary', 'Origin');
      expect(headers.containsHeaderValue('VARY', 'Origin'), isTrue);
      expect(headers.containsHeaderValue('Vary', 'origin'), isFalse);
      expect(headers.containsHeaderValue('Other', 'Origin'), isFalse);
    });

    test('== ignores name case and name order, not value order', () {
      final a = HttpHeaders()
        ..add('A', '1')
        ..add('B', '2')
        ..add('B', '3');
      final b = HttpHeaders()
        ..add('b', '2')
        ..add('a', '1')
        ..add('b', '3');
      final c = HttpHeaders()
        ..add('A', '1')
        ..add('B', '3')
        ..add('B', '2');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
      expect(HttpHeaders(), HttpHeaders());
    });

    test('readOnly is a view whose setters throw', () {
      final headers = HttpHeaders({'A': '1'});
      final view = HttpHeaders.readOnly(headers);
      expect(view.isReadOnly, isTrue);
      expect(() => view.set('A', '2'), throwsUnsupportedError);
      expect(() => view.add('B', '2'), throwsUnsupportedError);
      expect(() => view.remove('A'), throwsUnsupportedError);
      expect(() => view.clear(), throwsUnsupportedError);
      expect(() => view.contentType = 'text/plain', throwsUnsupportedError);
      headers.add('B', '2');
      expect(view['b'], '2');
      expect(view.copy().isReadOnly, isFalse);
    });
  });

  group('ResponseEntity', () {
    test('headers are read-only', () {
      final entity = ResponseEntity.ok('x');
      expect(() => entity.headers.set('A', '1'), throwsUnsupportedError);
      final built = ResponseEntity.status(201).header('A', ['1']).body('x');
      expect(() => built.headers.add('A', '2'), throwsUnsupportedError);
      expect(built.headers['a'], '1');
    });

    test('== compares status, headers and body', () {
      ResponseEntity<Object?> entity(int status, Object? body, [String? tag]) =>
          ResponseEntity(
            status,
            body: body,
            headers: HttpHeaders({'ETag': ?tag}),
          );
      expect(entity(200, 'a', 'v'), entity(200, 'a', 'v'));
      expect(entity(200, 'a').hashCode, entity(200, 'a').hashCode);
      expect(entity(200, 'a'), isNot(entity(201, 'a')));
      expect(entity(200, 'a'), isNot(entity(200, 'b')));
      expect(entity(200, 'a', 'v'), isNot(entity(200, 'a', 'w')));
      expect(
        entity(200, [
          {'a': 1},
        ]),
        entity(200, [
          {'a': 1},
        ]),
      );
      expect(entity(200, [1]).hashCode, entity(200, [1]).hashCode);
    });

    test('of and ofNullable: 200 with a body, 404 without', () {
      final found = ResponseEntity.of('book');
      expect(found.statusCode, HttpStatus.ok);
      expect(found.body, 'book');
      final missing = ResponseEntity.ofNullable<String>(null);
      expect(missing.statusCode, HttpStatus.notFound);
      expect(missing.hasBody, isFalse);
      expect(ResponseEntity.ofNullable(1).statusCode, 200);
    });

    test('headers() replaces the values of those names (putAll)', () {
      final entity = ResponseEntity.status(200)
          .header('X-A', ['1'])
          .header('X-B', ['keep'])
          .headers(
            HttpHeaders.fromEntries([
              const MapEntry('x-a', '2'),
              const MapEntry('X-A', '3'),
            ]),
          )
          .build<void>();
      expect(entity.headers.getAll('X-A'), ['2', '3']);
      expect(entity.headers.getAll('X-B'), ['keep']);
    });

    test('status codes need three digits, like HttpStatusCode.valueOf', () {
      for (final code in [99, 42, 0, -1, 1000]) {
        expect(() => ResponseEntity<void>(code), throwsArgumentError);
        expect(() => ResponseEntity.status(code), throwsArgumentError);
      }
      for (final code in [99, 42, -1, 1000]) {
        expect(() => HttpResponse(code), throwsArgumentError);
        expect(
          () => StreamedHttpResponse(code, body: const Stream.empty()),
          throwsArgumentError,
        );
      }
      expect(ResponseEntity<void>(100).statusCode, 100);
      expect(HttpResponse(999).statusCode.isError, isFalse);
      expect(ResponseEntity.status(599).build<void>().statusCode, 599);
    });

    test(
      'client responses accept status 0, a browser opaque redirect',
      () async {
        final response = HttpResponse(0);
        expect(response.statusCode, 0);
        expect(response.statusCode.is2xxSuccessful, isFalse);
        expect(response.statusCode.isError, isFalse);
        final streamed = StreamedHttpResponse(0, body: const Stream.empty());
        expect(streamed.statusCode, 0);
        expect(streamed.isSuccess, isFalse);
        expect((await streamed.read()).statusCode, 0);
      },
    );
  });
}
