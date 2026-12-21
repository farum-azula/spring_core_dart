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
}
