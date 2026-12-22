import 'dart:async';
import 'dart:io';

import 'package:spring_boot_starter_restclient/spring_auto_configuration.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

final ApplicationContextRunner _runner = const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration);

void main() {
  test('the context reads its addresses through the urlFetcher bean', () {
    _runner.run((context) {
      expect(context.startupFailure, isNull);
      expect(context, hasSingleBean<UrlFetcher>());
      expect(context.getBean<UrlFetcher>(), isA<RestClientUrlFetcher>());
    });
  });

  test('an address under a group base URL gets the group default '
      'headers', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.get,
        'https://cdn.example.com/private/ocean.yml',
      ).respond(200, body: 'name: ocean');
    await _runner
        .withBeanOverride<HttpTransport>(server)
        .withPropertyValues([
          'spring.http.serviceclient.themes.base-url=https://cdn.example.com/private/',
          'spring.http.serviceclient.themes.default-header.X-Api-Key=secret',
        ])
        .runAsync((context) async {
          final text = await context.context
              .getResource('https://cdn.example.com/private/ocean.yml')
              .readAsString();
          expect(text, 'name: ocean');
          expect(server.lastRequest.headers['X-Api-Key'], 'secret');
        });
  });

  test('an address outside every group gets no group header', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.get,
        'https://cdn.example.com/public/ocean.yml',
      ).respond(200, body: 'name: ocean');
    await _runner
        .withBeanOverride<HttpTransport>(server)
        .withPropertyValues([
          'spring.http.serviceclient.themes.base-url=https://cdn.example.com/private',
          'spring.http.serviceclient.themes.default-header.X-Api-Key=secret',
        ])
        .runAsync((context) async {
          await context.context
              .getResource('https://cdn.example.com/public/ocean.yml')
              .readAsBytes();
          expect(server.lastRequest.headers['X-Api-Key'], isNull);
        });
  });

  test('the cache headers of a request are sent and a 304 comes '
      'back', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, 'https://cdn.example.com/ocean.yml').respond(304);
    await _runner.withBeanOverride<HttpTransport>(server).runAsync((
      context,
    ) async {
      final resource = context.context.getResource(
        'https://cdn.example.com/ocean.yml',
      ) as UrlResource;
      final answer = await resource.fetch(headers: {'If-None-Match': '"v1"'});
      expect(answer.status, 304);
      expect(server.lastRequest.headers['If-None-Match'], '"v1"');
    });
  });

  test('a body past the request limit stops the read: by its Content-Length '
      'before any byte, else by the bytes read, and the stream is '
      'cancelled', () async {
    var cancelled = false;
    final server = MockHttpTransport()
      ..when(HttpMethod.get, 'https://cdn.example.com/big.bin').respond(
        200,
        bytes: List.filled(2000, 1),
        headers: {'Content-Length': '2000'},
      )
      ..when(
        HttpMethod.get,
        'https://cdn.example.com/endless.bin',
      ).respondStream(200, () {
        Timer? timer;
        late final StreamController<List<int>> out;
        out = StreamController<List<int>>(
          onListen: () => timer = Timer.periodic(
            const Duration(milliseconds: 1),
            (_) => out.add(List.filled(256, 1)),
          ),
          onCancel: () {
            cancelled = true;
            timer?.cancel();
          },
        );
        return out.stream;
      });
    await _runner.withBeanOverride<HttpTransport>(server).runAsync((
      context,
    ) async {
      final fetcher = context.getBean<UrlFetcher>();
      final tooLarge = throwsA(
        isA<DataBufferLimitException>().having((e) => e.limit, 'limit', 1000),
      );
      await expectLater(
        fetcher.fetch(
          UrlRequest(
            Uri.parse('https://cdn.example.com/big.bin'),
            configured: true,
            maxBytes: 1000,
          ),
        ),
        tooLarge,
      );
      await expectLater(
        fetcher.fetch(
          UrlRequest(
            Uri.parse('https://cdn.example.com/endless.bin'),
            configured: true,
            maxBytes: 1000,
          ),
        ),
        tooLarge,
      );
      expect(cancelled, isTrue);
    });
  });

  test('every status is the answer: its headers kept, the body of an error '
      'not read', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.get,
        'https://cdn.example.com/ocean.yml',
      ).respond(200, body: 'name: ocean', headers: {'ETag': '"v1"'})
      ..when(
        HttpMethod.get,
        'https://cdn.example.com/gone.yml',
      ).respond(404, body: 'not here');
    await _runner.withBeanOverride<HttpTransport>(server).runAsync((
      context,
    ) async {
      final fetcher = context.getBean<UrlFetcher>();
      final found = await fetcher.fetch(
        UrlRequest(
          Uri.parse('https://cdn.example.com/ocean.yml'),
          configured: true,
          maxBytes: 100,
        ),
      );
      expect(found.status, 200);
      expect(found.header('etag'), '"v1"');
      expect(String.fromCharCodes(found.bytes), 'name: ocean');
      final gone = await fetcher.fetch(
        UrlRequest(Uri.parse('https://cdn.example.com/gone.yml')),
      );
      expect(gone.status, 404);
      expect(gone.bytes, isEmpty);
    });
  });

  test('a host written in the configuration is allowed by itself, and '
      'a private address is not', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.write('ok');
      await request.response.close();
    });
    await _runner.runAsync((context) async {
      final fetcher = context.getBean<UrlFetcher>();
      final allowed = context.getBean<AllowedAddresses>();
      final remote = Uri.parse('https://cdn.example.invalid/a');
      await expectLater(
        fetcher.fetch(UrlRequest(remote)),
        throwsA(isA<ResourceAccessException>()),
      );
      expect(allowed.allowsHostName('cdn.example.invalid'), isFalse);
      await expectLater(
        fetcher.fetch(UrlRequest(remote, configured: true)),
        throwsA(isA<ResourceAccessException>()),
      );
      expect(allowed.allowsHostName('cdn.example.invalid', port: 443), isTrue);
      await expectLater(
        fetcher.fetch(
          UrlRequest(
            Uri.parse('http://127.0.0.1:${server.port}/'),
            configured: true,
          ),
        ),
        throwsA(isA<ResourceAccessException>()),
      );
    });
  });
}
