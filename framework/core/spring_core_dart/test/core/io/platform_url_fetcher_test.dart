@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_core_dart/src/core/io/url_redirects.dart';
import 'package:test/test.dart';

Future<HttpServer> _serve(void Function(HttpRequest request) handle) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen(handle);
  return server;
}

Uri _at(HttpServer server, String path) =>
    Uri.parse('http://127.0.0.1:${server.port}$path');

void main() {
  group('the redirect rule', () {
    final https = Uri.parse('https://files.example.com/a.yml');

    test('a redirect to the same scheme is followed, relative too', () {
      expect(
        UrlRedirects.next(
          https,
          302,
          '/b.yml',
          count: 1,
          allowInsecure: false,
        ),
        Uri.parse('https://files.example.com/b.yml'),
      );
    });

    test('https to http is not followed unless insecure connections are '
        'allowed', () {
      const location = 'http://files.example.com/a.yml';
      expect(
        UrlRedirects.next(https, 301, location, count: 1, allowInsecure: false),
        isNull,
      );
      expect(
        UrlRedirects.next(https, 301, location, count: 1, allowInsecure: true),
        Uri.parse(location),
      );
    });

    test('another scheme, a sixth redirect or no Location is not followed', () {
      expect(
        UrlRedirects.next(
          https,
          302,
          'file:///etc/passwd',
          count: 1,
          allowInsecure: true,
        ),
        isNull,
      );
      expect(
        UrlRedirects.next(https, 302, '/b', count: 6, allowInsecure: false),
        isNull,
      );
      expect(
        UrlRedirects.next(https, 302, null, count: 1, allowInsecure: false),
        isNull,
      );
      expect(
        UrlRedirects.next(https, 200, '/b', count: 1, allowInsecure: false),
        isNull,
      );
    });

    test('the headers go on to the same origin only', () {
      const headers = {'X-Api-Key': 'secret'};
      expect(
        UrlRedirects.headers(
          https,
          Uri.parse('https://FILES.example.com/b'),
          headers,
        ),
        headers,
      );
      expect(
        UrlRedirects.headers(
          https,
          Uri.parse('https://files.example.com:8443/b'),
          headers,
        ),
        isEmpty,
      );
      expect(
        UrlRedirects.headers(
          https,
          Uri.parse('https://cdn.example/b'),
          headers,
        ),
        isEmpty,
      );
    });
  });

  group('PlatformUrlFetcher', () {
    test('a redirect on the same origin keeps the headers', () async {
      final keys = <String?>[];
      final server = await _serve((request) {
        keys.add(request.headers.value('x-api-key'));
        if (request.uri.path == '/old') {
          request.response
            ..statusCode = 302
            ..headers.set('location', '/new');
        } else {
          request.response.write('moved');
        }
        unawaited(request.response.close());
      });
      addTearDown(server.close);
      final answer = await const PlatformUrlFetcher().fetch(
        UrlRequest(_at(server, '/old'), headers: const {'X-Api-Key': 'k'}),
      );
      expect(answer.status, 200);
      expect(utf8.decode(answer.bytes), 'moved');
      expect(keys, ['k', 'k']);
    });

    test('a redirect to another origin gets none of the headers', () async {
      final keys = <String?>[];
      final target = await _serve((request) {
        keys.add(request.headers.value('x-api-key'));
        request.response.write('elsewhere');
        unawaited(request.response.close());
      });
      addTearDown(target.close);
      final origin = await _serve((request) {
        request.response
          ..statusCode = 307
          ..headers.set('location', '${_at(target, '/file')}');
        unawaited(request.response.close());
      });
      addTearDown(origin.close);
      final answer = await const PlatformUrlFetcher().fetch(
        UrlRequest(_at(origin, '/file'), headers: const {'X-Api-Key': 'k'}),
      );
      expect(utf8.decode(answer.bytes), 'elsewhere');
      expect(keys, [null]);
    });

    test('a redirect loop is answered, and the read names it', () async {
      final server = await _serve((request) {
        request.response
          ..statusCode = 302
          ..headers.set('location', '/again');
        unawaited(request.response.close());
      });
      addTearDown(server.close);
      final resource = UrlResource(_at(server, '/again'));
      await expectLater(
        resource.readAsBytes,
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            allOf(contains('HTTP 302'), contains('a redirect not followed')),
          ),
        ),
      );
    });

    test('a server that does not answer in time fails the read', () async {
      final server = await _serve((_) {});
      addTearDown(() => server.close(force: true));
      const fetcher = PlatformUrlFetcher(timeout: Duration(milliseconds: 200));
      await expectLater(
        fetcher.fetch(UrlRequest(_at(server, '/slow'))),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            contains('no answer within'),
          ),
        ),
      );
    });
  });

  group('the size limit', () {
    Matcher tooLarge(int limit) => throwsA(
      isA<DataBufferLimitException>()
          .having((e) => e.limit, 'limit', limit)
          .having((e) => e.message, 'message', contains('more than $limit')),
    );

    test('a Content-Length over the limit fails before the body is read, and '
        'the stream is cancelled', () async {
      var listened = false;
      var cancelled = false;
      final chunks = StreamController<List<int>>(
        onListen: () => listened = true,
        onCancel: () => cancelled = true,
      );
      final request = UrlRequest(
        Uri.parse('https://files.example.com/big.bin'),
        maxBytes: 10,
      );
      await expectLater(
        request.readBody(chunks.stream, contentLength: 11),
        tooLarge(10),
      );
      expect(listened, isTrue);
      expect(cancelled, isTrue);
    });

    test('a body without a length stops at the chunk past the limit, and the '
        'stream is cancelled', () async {
      var cancelled = false;
      var sent = 0;
      late final StreamController<List<int>> chunks;
      chunks = StreamController<List<int>>(
        onListen: () async {
          while (!cancelled && sent < 100) {
            sent++;
            chunks.add(List.filled(4, sent));
            await Future<void>.delayed(Duration.zero);
          }
        },
        onCancel: () => cancelled = true,
      );
      final request = UrlRequest(
        Uri.parse('https://files.example.com/endless'),
        maxBytes: 10,
      );
      await expectLater(request.readBody(chunks.stream), tooLarge(10));
      expect(cancelled, isTrue);
      expect(sent, lessThan(100));
    });

    test('a body of exactly the limit, or any body without one, is read '
        'whole', () async {
      final limited = UrlRequest(Uri.parse('https://a.example/'), maxBytes: 8);
      final exact = await limited.readBody(
        Stream.fromIterable([
          [1, 2, 3, 4],
          [5, 6, 7, 8],
        ]),
        contentLength: 8,
      );
      expect(exact, [1, 2, 3, 4, 5, 6, 7, 8]);
      final unlimited = await UrlRequest(
        Uri.parse('https://a.example/'),
      ).readBody(Stream.value(List.filled(100, 1)), contentLength: 100);
      expect(unlimited, hasLength(100));
    });

    test('the platform fetcher refuses an answer whose Content-Length is over '
        'the limit', () async {
      final server = await _serve((request) {
        request.response
          ..contentLength = 2000
          ..add(List.filled(2000, 7));
        unawaited(request.response.close());
      });
      addTearDown(() => server.close(force: true));
      await expectLater(
        const PlatformUrlFetcher().fetch(
          UrlRequest(_at(server, '/big'), maxBytes: 1000),
        ),
        tooLarge(1000),
      );
    });

    test('the platform fetcher stops an endless answer at the limit and '
        'closes the connection', () async {
      final closed = Completer<void>();
      final server = await _serve((request) async {
        final response = request.response..bufferOutput = false;
        unawaited(
          response.done.then<void>((_) {}, onError: (_) {}).whenComplete(() {
            if (!closed.isCompleted) {
              closed.complete();
            }
          }),
        );
        while (!closed.isCompleted) {
          response.add(List.filled(512, 1));
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      });
      addTearDown(() => server.close(force: true));
      await expectLater(
        const PlatformUrlFetcher().fetch(
          UrlRequest(_at(server, '/endless'), maxBytes: 4096),
        ),
        tooLarge(4096),
      );
      await closed.future.timeout(const Duration(seconds: 5));
    });

    test('the platform fetcher reads an answer within the limit', () async {
      final server = await _serve((request) {
        request.response.write('small');
        unawaited(request.response.close());
      });
      addTearDown(() => server.close(force: true));
      final answer = await const PlatformUrlFetcher().fetch(
        UrlRequest(_at(server, '/small'), maxBytes: 5),
      );
      expect(utf8.decode(answer.bytes), 'small');
    });
  });
}
