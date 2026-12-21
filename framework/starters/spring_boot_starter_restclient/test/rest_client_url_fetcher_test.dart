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
