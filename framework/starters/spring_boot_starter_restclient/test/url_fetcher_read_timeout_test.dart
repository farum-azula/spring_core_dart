// The clients' read timeout covers the body of a location: a download that
// stalls midway fails, whatever its status.
import 'dart:io';

import 'package:spring_boot_starter_restclient/spring_auto_configuration.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

void main() {
  for (final status in [200, 500]) {
    test('a $status whose body stalls fails after the read timeout', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        final response = request.response
          ..statusCode = status
          ..contentLength = 1000
          ..bufferOutput = false
          ..add(List.filled(10, 1));
        await response.flush();
      });
      await const ApplicationContextRunner()
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
          .withPropertyValues([
            'spring.http.clients.read-timeout=500ms',
            'spring.http.clients.allowed-addresses=127.0.0.1',
          ])
          .runAsync((context) async {
            final read = context.getBean<UrlFetcher>().fetch(
              UrlRequest(
                Uri.parse('http://127.0.0.1:${server.port}/shop.glb'),
                configured: true,
                maxBytes: 5000,
              ),
            );
            await expectLater(
              read.timeout(const Duration(seconds: 5)),
              throwsA(isA<ResourceAccessException>()),
            );
          });
    });
  }
}
