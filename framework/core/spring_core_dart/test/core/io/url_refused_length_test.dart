// An answer whose Content-Length is over the limit fails before its body
// comes, on the VM and with `fetch`:
//
//   dart test -p vm,node test/core/io/url_refused_length_test.dart
@TestOn('vm || node')
library;

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

const _server = r'''
import 'dart:async';
import 'dart:io';

import 'package:stream_channel/stream_channel.dart';

Future<void> hybridMain(StreamChannel<Object?> channel) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((socket) {
    socket.listen(
      (_) => socket.write('HTTP/1.1 200 OK\r\nContent-Length: 5000\r\n\r\n'),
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
  test('a Content-Length over the limit fails before any byte of the '
      'body', () async {
    final channel = spawnHybridCode(_server, stayAlive: true);
    addTearDown(channel.sink.close);
    final port = await channel.stream.first;
    const fetcher = PlatformUrlFetcher(timeout: Duration(seconds: 3));
    final read = fetcher.fetch(
      UrlRequest(Uri.parse('http://127.0.0.1:$port/shop.glb'), maxBytes: 1000),
    );
    await expectLater(read, throwsA(isA<DataBufferLimitException>()));
  });
}
