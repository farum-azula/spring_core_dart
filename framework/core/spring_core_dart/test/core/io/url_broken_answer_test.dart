// A server that breaks off, or that never ends the body of a redirect, on
// the VM and with `fetch`:
//
//   dart test -p vm,node test/core/io/url_broken_answer_test.dart
@TestOn('vm || node')
library;

import 'dart:convert';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

const _server = r'''
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:stream_channel/stream_channel.dart';

Future<void> hybridMain(StreamChannel<Object?> channel) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((socket) {
    socket.listen(
      (bytes) async {
        final path = ascii.decode(bytes).split(' ')[1];
        if (path.startsWith('/broken')) {
          socket.write('HTTP/1.1 200 OK\r\nContent-Length: 1000\r\n\r\nname');
          await socket.flush();
          socket.destroy();
        } else if (path.startsWith('/moved')) {
          socket.write(
            'HTTP/1.1 302 Found\r\nLocation: /file\r\n'
            'Content-Length: 1000\r\n\r\nmoved',
          );
        } else {
          socket.write('HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nocean');
        }
      },
      onError: (Object _) {},
      onDone: socket.destroy,
    );
    unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
  });
  channel.sink.add(server.port);
  await channel.stream.drain<void>();
  await server.close();
}
''';

void main() {
  late Uri base;
  const fetcher = PlatformUrlFetcher(timeout: Duration(seconds: 4));

  setUp(() async {
    final channel = spawnHybridCode(_server, stayAlive: true);
    addTearDown(channel.sink.close);
    final port = await channel.stream.first;
    base = Uri.parse('http://ada:pa55w0rd@127.0.0.1:$port');
  });

  test('an answer that breaks off is named without the password and token of '
      'its address', () async {
    final url = base.resolve('/broken?token=s3cr3t');
    for (final limit in [null, 5000]) {
      await expectLater(
        fetcher.fetch(UrlRequest(url, maxBytes: limit)),
        throwsA(
          isA<Exception>().having(
            (e) => '$e',
            'text',
            allOf(
              contains('/broken?token=******]'),
              isNot(contains('pa55w0rd')),
              isNot(contains('s3cr3t')),
            ),
          ),
        ),
      );
    }
  });

  test('a redirect is followed though its body does not come', () async {
    final answer = await fetcher.fetch(UrlRequest(base.resolve('/moved')));
    expect(utf8.decode(answer.bytes), 'ocean');
  });
}
