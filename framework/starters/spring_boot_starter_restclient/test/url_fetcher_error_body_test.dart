// The body of an error status is read up to the request's limit and dropped:
// a server cannot fill the memory with one.
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_starter_restclient/spring_auto_configuration.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

void main() {
  test('the body of an error status stops at the request limit', () async {
    const megabyte = 1024 * 1024;
    var sent = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final response = request.response
        ..statusCode = 500
        ..bufferOutput = false;
      final chunks = Stream.fromIterable(
        Iterable.generate(200, (_) {
          sent += megabyte;
          return Uint8List(megabyte);
        }),
      );
      try {
        await response.addStream(chunks);
        await response.close();
      } on IOException {
        return;
      }
    });
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withPropertyValues(['spring.http.clients.allowed-addresses=127.0.0.1'])
        .runAsync((context) async {
          final answer = await context.getBean<UrlFetcher>().fetch(
            UrlRequest(
              Uri.parse('http://127.0.0.1:${server.port}/shop.glb'),
              configured: true,
              maxBytes: megabyte,
            ),
          );
          expect(answer.status, 500);
          expect(answer.bytes, isEmpty);
          expect(sent, lessThan(50 * megabyte));
        });
  });
}
