// A location whose connection breaks in the middle of its body fails as any
// other call without an answer: a ResourceAccessException, which @Retryable
// may retry, without the query of the address. On node too:
//
//   dart test -p vm,node test/url_fetcher_broken_body_test.dart
@TestOn('vm || node')
library;

import 'package:spring_boot_starter_restclient/spring_auto_configuration.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _server = r'''
import 'dart:async';
import 'dart:io';

import 'package:stream_channel/stream_channel.dart';

Future<void> hybridMain(StreamChannel<Object?> channel) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((socket) {
    socket.listen((_) {
      socket.write('HTTP/1.1 200 OK\r\nContent-Length: 1000\r\n\r\nname: oc');
      Timer(const Duration(milliseconds: 100), socket.destroy);
    }, onError: (Object _) {});
    unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
  });
  channel.sink.add(server.port);
  await channel.stream.drain<void>();
  await server.close();
}
''';

void main() {
  test('a body that breaks midway is a ResourceAccessException without the '
      'token of the address', () async {
    prepareTestPlatform();
    final channel = spawnHybridCode(_server, stayAlive: true);
    addTearDown(channel.sink.close);
    final port = await channel.stream.first;
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withPropertyValues(['spring.http.clients.allowed-addresses=127.0.0.1'])
        .runAsync((context) async {
          final read = context.getBean<UrlFetcher>().fetch(
            UrlRequest(
              Uri.parse('http://127.0.0.1:$port/ocean.yml?token=s3cr3t'),
              configured: true,
              maxBytes: 5000,
            ),
          );
          await expectLater(
            read,
            throwsA(
              isA<ResourceAccessException>().having(
                (e) => '$e ${e.cause}',
                'text',
                isNot(contains('s3cr3t')),
              ),
            ),
          );
        });
  });
}
