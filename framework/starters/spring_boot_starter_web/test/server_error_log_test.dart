// The log line of a request whose handler failed names its address without
// the credentials of its query.
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io' as io;

import 'package:spring_boot_starter_web/io.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:test/test.dart';

void main() {
  test('a request that failed is logged without its token', () async {
    final lines = <String>[];
    addTearDown(SpringLog.listen((record) => lines.add(record.message)));
    final server = IoWebServer(
      FunctionHttpHandler((request, response) => throw StateError('broken')),
      const ServerProperties().copyWith(port: 0, address: '127.0.0.1'),
    );
    await server.start();
    addTearDown(server.stop);
    final socket = await io.Socket.connect('127.0.0.1', server.port);
    addTearDown(socket.destroy);
    socket.write(
      'GET /books?page=2&token=s3cr3t HTTP/1.1\r\nHost: localhost\r\n'
      'Connection: close\r\n\r\n',
    );
    final answer = await latin1.decodeStream(socket);
    expect(answer, startsWith('HTTP/1.1 500'));
    expect(lines, contains('Request GET /books?page=2&token=****** failed'));
  });
}
