import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

final class _Recorder implements UrlFetcher {
  _Recorder(this.answer);

  final UrlAnswer Function(UrlRequest request) answer;

  final requests = <UrlRequest>[];

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    requests.add(request);
    return answer(request);
  }
}

final class _Cdn implements ProtocolResolver {
  const _Cdn();

  @override
  Resource? resolve(String location, ResourceLoader loader) =>
      location.startsWith('cdn:')
      ? ByteArrayResource(
          Uint8List.fromList(utf8.encode(location.substring(4))),
        )
      : null;
}

UrlAnswer _ok(String body) =>
    UrlAnswer(status: 200, bytes: Uint8List.fromList(utf8.encode(body)));

void main() {
  group('github:', () {
    test('owner, repository, path and a ref read the raw file', () {
      final resource = DefaultResourceLoader().getResource(
        'github:acme/themes/themes/ocean.yml@v1',
      );
      expect(resource, isA<UrlResource>());
      expect(
        resource.uri.toString(),
        'https://raw.githubusercontent.com/acme/themes/v1/themes/ocean.yml',
      );
    });

    test('without a ref the default branch is read', () {
      expect(
        DefaultResourceLoader().getResource('github:o/r/f.yml').uri.toString(),
        'https://raw.githubusercontent.com/o/r/HEAD/f.yml',
      );
    });

    test('without a path nothing is read, and the description says why', () {
      final resource = DefaultResourceLoader().getResource('github:o/r');
      expect(resource, isA<DescriptiveResource>());
      expect(resource.exists(), isFalse);
      expect(resource.description, contains('github:owner/repo/path'));
    });
  });

  group('UrlFetcher', () {
    test('an address is read through the loader fetcher', () async {
      final fetcher = _Recorder((_) => _ok('hello'));
      final loader = DefaultResourceLoader(urlFetcher: fetcher);
      final text = await loader
          .getResource('https://cdn.example.com/a.txt')
          .readAsString();
      expect(text, 'hello');
      expect(fetcher.requests.single.method, 'GET');
      expect(
        fetcher.requests.single.url.toString(),
        'https://cdn.example.com/a.txt',
      );
      expect(fetcher.requests.single.configured, isFalse);
    });

    test('a resource of the configuration says so to the fetcher', () async {
      final fetcher = _Recorder((_) => _ok('x'));
      final resource = DefaultResourceLoader(
        urlFetcher: fetcher,
      ).getResource('https://cdn.example.com/a.txt') as UrlResource;
      await resource.asConfigured(allowInsecure: true).readAsBytes();
      expect(fetcher.requests.single.configured, isTrue);
      expect(fetcher.requests.single.allowInsecure, isTrue);
    });

    test('fetch sends the headers and returns a 304 as it is', () async {
      final fetcher = _Recorder((_) => UrlAnswer(status: 304));
      final resource = UrlResource(
        Uri.parse('https://cdn.example.com/a.txt'),
        fetcher: fetcher,
      );
      final answer = await resource.fetch(headers: {'If-None-Match': '"v1"'});
      expect(answer.status, 304);
      expect(fetcher.requests.single.headers, {'If-None-Match': '"v1"'});
    });

    test('an error status fails the read, naming the status', () async {
      final resource = UrlResource(
        Uri.parse('https://cdn.example.com/a.txt'),
        fetcher: _Recorder((_) => UrlAnswer(status: 503)),
      );
      await expectLater(
        resource.readAsBytes(),
        throwsA(predicate((Object e) => '$e'.contains('503'))),
      );
    });

    test('exists asks HEAD, then GET when HEAD is refused', () async {
      final fetcher = _Recorder(
        (request) => UrlAnswer(status: request.method == 'HEAD' ? 405 : 200),
      );
      final resource = UrlResource(
        Uri.parse('https://cdn.example.com/a.txt'),
        fetcher: fetcher,
      );
      final exists = await resource.existsAsync();
      expect(exists, isTrue);
      expect([for (final r in fetcher.requests) r.method], ['HEAD', 'GET']);
    });

    test('a 404 or no answer means it does not exist', () async {
      final missing = UrlResource(
        Uri.parse('https://cdn.example.com/a.txt'),
        fetcher: _Recorder((_) => UrlAnswer(status: 404)),
      );
      final unreachable = UrlResource(
        Uri.parse('https://cdn.example.com/a.txt'),
        fetcher: _Recorder((_) => throw const FormatException('refused')),
      );
      final first = await missing.existsAsync();
      final second = await unreachable.existsAsync();
      expect(first, isFalse);
      expect(second, isFalse);
    });

    test('a relative resource keeps the fetcher and the flags', () async {
      final fetcher = _Recorder((_) => _ok('x'));
      final resource = UrlResource(
        Uri.parse('https://cdn.example.com/dir/a.txt'),
        fetcher: fetcher,
      ).asConfigured().createRelative('b.txt');
      await resource.readAsBytes();
      expect(
        fetcher.requests.single.url.toString(),
        'https://cdn.example.com/dir/b.txt',
      );
      expect(fetcher.requests.single.configured, isTrue);
    });

    test('a fetcher that ignores the limit is caught once the body is '
        'read', () async {
      final resource = UrlResource(
        Uri.parse('https://cdn.example.com/a.txt?token=s3cr3t'),
        fetcher: _Recorder((_) => _ok('hello')),
        maxBytes: 4,
      );
      await expectLater(
        resource.readAsString(),
        throwsA(
          isA<DataBufferLimitException>().having(
            (e) => e.message,
            'message',
            'Cannot read URL [https://cdn.example.com/a.txt?token=******]: '
                'more than 4 bytes',
          ),
        ),
      );
    });

    test('a body past the limit fails on the fake clock of a widget test, '
        'which waits for nothing outside it', () {
      final request = UrlRequest(
        Uri.parse('https://cdn.example.com/a.txt'),
        maxBytes: 4,
      );
      fakeAsync((async) {
        Object? failure;
        unawaited(
          request
              .readBody(Stream.value(utf8.encode('hello')))
              .then<void>((_) {}, onError: (Object error) => failure = error),
        );
        async.flushMicrotasks();
        expect(failure, isA<DataBufferLimitException>());
      });
    });

    test('of two limits the smaller holds, a negative one is none', () async {
      Future<int?> limitOf({int? own, int? given}) async {
        final fetcher = _Recorder((_) => _ok('a file'));
        final resource = UrlResource(
          Uri.parse('https://cdn.example.com/a.txt'),
          fetcher: fetcher,
          maxBytes: own,
        );
        final answer = await resource.fetch(maxBytes: given);
        expect(answer.bytes, hasLength(6));
        return fetcher.requests.single.maxBytes;
      }

      expect(await limitOf(own: 100, given: 10), 10);
      expect(await limitOf(own: 10, given: 100), 10);
      expect(await limitOf(own: 10, given: -1), 10);
      expect(await limitOf(own: -1, given: 10), 10);
      expect(await limitOf(own: 10), 10);
      expect(await limitOf(given: 10), 10);
      // No limit, though the body is larger than -1 bytes.
      await limitOf(own: -1);
      await limitOf(given: -1);
      expect(await limitOf(), isNull);
    });

    test('the answer headers are read whatever their case', () {
      final answer = UrlAnswer(status: 200, headers: {'ETag': '"v1"'});
      expect(answer.header('etag'), '"v1"');
      expect(answer.header('ETAG'), '"v1"');
    });
  });

  group('beans of the context', () {
    test('a ProtocolResolver bean serves its prefix without registering '
        'it', () {
      final context = AnnotationConfigApplicationContext([
        BeanModule('test', [
          BeanDefinition<_Cdn>(
            name: 'cdn',
            types: const [ProtocolResolver],
            create: (_) => const _Cdn(),
          ),
        ]),
      ])..refresh();
      addTearDown(context.close);
      expect(
        context.getResource('cdn:hello').readAsStringSync(),
        'hello',
      );
    });

    test('a UrlFetcher bean reads every address of the context', () async {
      final fetcher = _Recorder((_) => _ok('from the bean'));
      final context = AnnotationConfigApplicationContext([
        BeanModule('test', [
          BeanDefinition<_Recorder>(
            name: 'fetcher',
            types: const [UrlFetcher],
            create: (_) => fetcher,
          ),
        ]),
      ])..refresh();
      addTearDown(context.close);
      final text = await context
          .getResource('https://cdn.example.com/a.txt')
          .readAsString();
      expect(text, 'from the bean');
    });

    test('@Value marks an address as one of the configuration', () async {
      final fetcher = _Recorder((_) => _ok('x'));
      final context = AnnotationConfigApplicationContext([
        BeanModule('test', [
          BeanDefinition<_Recorder>(
            name: 'fetcher',
            types: const [UrlFetcher],
            create: (_) => fetcher,
          ),
          BeanDefinition<Resource>(
            name: 'page',
            create: (r) => r.value<Resource>('https://cdn.example.com/a.txt'),
          ),
        ]),
      ])..refresh();
      addTearDown(context.close);
      final page = context.getBeanByName('page') as Resource;
      await page.readAsBytes();
      expect(page, isA<UrlResource>());
      expect(fetcher.requests.single.configured, isTrue);
    });
  });
}
