// A streamed body waits for its reader on every platform: what a slow one
// has not taken stays with the server, not in memory.
//
//   dart test -p vm,node test/client/streamed_body_pause_test.dart
@TestOn('vm || node')
library;

import 'dart:async';

import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

const int _mebibyte = 1024 * 1024;

// Sends its port, then what it has written of the 128 MiB of its answer
// whenever it is asked.
const _server = '''
import 'dart:io';
import 'dart:typed_data';

import 'package:stream_channel/stream_channel.dart';

Future<void> hybridMain(StreamChannel<Object?> channel) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.autoCompress = false;
  var written = 0;
  server.listen((request) async {
    final response = request.response..bufferOutput = false;
    try {
      while (written < 128 * 1024 * 1024) {
        response.add(Uint8List(64 * 1024));
        await response.flush();
        written += 64 * 1024;
      }
      await response.close();
    } on Object {
      // The client is gone.
    }
  });
  channel.sink.add(server.port);
  await for (final _ in channel.stream) {
    channel.sink.add(written);
  }
  await server.close(force: true);
}
''';

void main() {
  test('a reader that waits holds the server back, and goes on where it '
      'was', () async {
    final channel = spawnHybridCode(_server, stayAlive: true);
    addTearDown(channel.sink.close);
    final events = StreamIterator(channel.stream);
    await events.moveNext();
    final port = events.current;
    final transport = platformHttpTransport();
    addTearDown(transport.close);
    final response = await transport.stream(
      HttpRequest(
        method: HttpMethod.get,
        url: Uri.parse('http://127.0.0.1:$port/scan'),
      ),
    );
    final body = StreamIterator(response.body);
    addTearDown(body.cancel);
    expect(await body.moveNext(), isTrue);
    var read = body.current.length;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    channel.sink.add('written?');
    await events.moveNext();
    expect(events.current, lessThan(32 * _mebibyte));
    while (read < 40 * _mebibyte) {
      expect(await body.moveNext(), isTrue);
      read += body.current.length;
    }
  });
}
