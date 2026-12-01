// IoHttpTransport closes the connection of a response given up before its
// end: a streamed body cancelled, a request whose timeout runs out (or that
// its caller aborts) while the body still comes. A body read on in the
// background would keep the connection open as long as the server writes.
// A body read to its end leaves its connection to be reused.
//
// The server sees the connection end as its response's `done` (on Linux
// the writes after it are dropped without an error) or as a write that
// fails (macOS).
@TestOn('vm')
@Tags(['integration'])
library;

import 'dart:async';
import 'dart:io' as io;

import 'package:spring_web_dart/io.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

// How long a test waits for the server to see what the client did: an
// upper bound under a loaded machine, not a measure of speed.
const _serverWait = Duration(seconds: 10);

void main() {
  late io.HttpServer server;
  late Uri base;
  // Completed when the client closed the connection of an endless response.
  var broken = Completer<void>();
  // The client's port of each request to /short, as the server saw it.
  final clientPorts = <int>[];

  setUp(() async {
    broken = Completer<void>();
    clientPorts.clear();
    server = await io.HttpServer.bind(io.InternetAddress.loopbackIPv4, 0);
    base = Uri.parse('http://127.0.0.1:${server.port}');
    server.listen((request) async {
      final response = request.response..bufferOutput = false;
      if (request.uri.path == '/short') {
        clientPorts.add(request.connectionInfo!.remotePort);
        response.write('a few words');
        await response.close();
        return;
      }
      // /endless: a chunk every few milliseconds, without end.
      response.headers.contentType = io.ContentType.text;
      void ended([Object? _]) {
        if (!broken.isCompleted) {
          broken.complete();
        }
      }

      response.done.then(ended, onError: ended).ignore();
      // Written, not flushed: on Linux a flush waits for ever once the
      // client is gone, and the response's done never comes.
      Timer.periodic(const Duration(milliseconds: 10), (timer) {
        if (broken.isCompleted) {
          timer.cancel();
          return;
        }
        try {
          response.write('a line of the catalog\n');
        } on Object {
          timer.cancel();
          ended();
        }
      });
    });
  });

  tearDown(() => server.close(force: true));

  HttpRequest get(String path, {Duration? timeout}) => HttpRequest(
    method: HttpMethod.get,
    url: base.resolve(path),
    timeout: timeout,
  );

  test('a streamed body cancelled before its end closes its '
      'connection', () async {
    final transport = IoHttpTransport();
    addTearDown(transport.close);
    final response = await transport.stream(get('/endless'));
    final first = Completer<void>();
    final subscription = response.body.listen((_) {
      if (!first.isCompleted) {
        first.complete();
      }
    });
    await first.future.timeout(_serverWait);
    await subscription.cancel();
    await broken.future.timeout(_serverWait);
  });

  test('a request whose timeout runs out while the body still comes closes '
      'its connection', () async {
    final transport = IoHttpTransport();
    addTearDown(transport.close);
    await expectLater(
      transport.send(
        get('/endless', timeout: const Duration(milliseconds: 300)),
      ),
      throwsA(
        isA<HttpTransportException>().having(
          (e) => e.isTimeout,
          'timeout',
          true,
        ),
      ),
    );
    await broken.future.timeout(_serverWait);
  });

  test('a request its caller aborts while the body still comes closes its '
      'connection', () async {
    final transport = IoHttpTransport();
    addTearDown(transport.close);
    final abort = Completer<void>();
    final sent = transport.send(
      HttpRequest(
        method: HttpMethod.get,
        url: base.resolve('/endless'),
        abort: abort.future,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
    abort.complete();
    await expectLater(sent, throwsA(isA<HttpTransportException>()));
    await broken.future.timeout(_serverWait);
  });

  test('a streamed body cancelled on a transport with an allow list closes '
      'its connection', () async {
    final transport = IoHttpTransport(
      allowedAddresses: AllowedAddresses(['127.0.0.1']),
    );
    addTearDown(transport.close);
    final response = await transport.stream(get('/endless'));
    final subscription = response.body.listen((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await subscription.cancel();
    await broken.future.timeout(_serverWait);
  });

  test('a body read to its end leaves its connection to be reused', () async {
    final transport = IoHttpTransport();
    addTearDown(transport.close);
    expect((await transport.send(get('/short'))).bodyText, 'a few words');
    final streamed = await transport.stream(get('/short'));
    await streamed.body.drain<void>();
    expect((await transport.send(get('/short'))).bodyText, 'a few words');
    expect(clientPorts, hasLength(3));
    expect(clientPorts.toSet(), hasLength(1), reason: 'one connection');
  });
}
