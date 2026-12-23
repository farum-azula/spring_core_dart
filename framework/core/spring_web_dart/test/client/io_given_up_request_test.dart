// A request IoHttpTransport has given up goes no further: not when its
// connection opens later, not to the target of a redirect whose body hangs.
// What it opened is closed, and an error of the caller's own (a header that
// cannot be sent, a source of an upload that stalls) is named.
@TestOn('vm')
@Tags(['integration'])
library;

import 'dart:async';
import 'dart:io' as io;

import 'package:spring_web_dart/io.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

const _connected = Duration(milliseconds: 250);
const _shorter = Duration(milliseconds: 60);

void main() {
  late io.ServerSocket server;
  late Uri base;
  // The first line of every request, and the connections still open.
  final lines = <String>[];
  final open = <io.Socket>{};
  var accepted = 0;

  setUp(() async {
    lines.clear();
    open.clear();
    accepted = 0;
    server = await io.ServerSocket.bind(io.InternetAddress.loopbackIPv4, 0);
    base = Uri.parse('http://books.test:${server.port}');
    server.listen((socket) {
      accepted++;
      open.add(socket);
      void gone([Object? _]) {
        open.remove(socket);
        socket.destroy();
      }

      socket.done.then(gone, onError: gone).ignore();
      socket.listen(
        (data) {
          final line = String.fromCharCodes(data).split('\r\n').first;
          lines.add(line);
          // A redirect whose announced body never comes.
          if (line.startsWith('GET /moved')) {
            socket.write(
              'HTTP/1.1 302 Found\r\nLocation: /new\r\n'
              'Content-Length: 5000\r\n\r\n',
            );
          }
        },
        onDone: gone,
        onError: gone,
      );
    });
  });

  tearDown(() => server.close());

  // Finds the server, after [wait].
  IoHttpTransport transport({Duration wait = Duration.zero}) {
    final transport = IoHttpTransport(
      allowedAddresses: AllowedAddresses(const ['127.0.0.1', 'books.test']),
      lookup: (host) async {
        await Future<void>.delayed(wait);
        return [io.InternetAddress.loopbackIPv4];
      },
    );
    addTearDown(transport.close);
    return transport;
  }

  Future<void> eventually(bool Function() reached) async {
    final watch = Stopwatch()..start();
    while (!reached() && watch.elapsed < const Duration(seconds: 10)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  final timedOut = throwsA(
    isA<HttpTransportException>().having((e) => e.isTimeout, 'timeout', isTrue),
  );

  HttpRequest order({Duration? timeout, Duration? connectTimeout}) =>
      HttpRequest(
        method: HttpMethod.post,
        url: base.resolve('/orders'),
        body: 'one book'.codeUnits,
        timeout: timeout,
        connectTimeout: connectTimeout,
      );

  test('a request whose timeout runs out before its connection is open is '
      'not sent', () async {
    final slow = transport(wait: _connected);
    await expectLater(slow.send(order(timeout: _shorter)), timedOut);
    await expectLater(slow.stream(order(timeout: _shorter)), timedOut);
    await eventually(() => accepted == 2 && open.isEmpty);
    expect(accepted, 2);
    expect(open, isEmpty);
    expect(lines, isEmpty);
  });

  test('a connection that opens after the connect timeout is closed', () async {
    final slow = transport(wait: _connected);
    await expectLater(slow.send(order(connectTimeout: _shorter)), timedOut);
    await eventually(() => accepted == 1 && open.isEmpty);
    expect(accepted, 1);
    expect(open, isEmpty);
    expect(lines, isEmpty);
  });

  test('a timeout in the body of a redirect: its target is not '
      'requested', () async {
    final request = HttpRequest(
      method: HttpMethod.get,
      url: base.resolve('/moved'),
      timeout: _connected,
    );
    await expectLater(transport().send(request), timedOut);
    // Longer than the second the body of a redirect is given.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(lines, ['GET /moved HTTP/1.1']);
    expect(open, isEmpty);
  });

  test('a header that cannot be sent is named without its value, the '
      'connection closed', () async {
    final request = HttpRequest(
      method: HttpMethod.get,
      url: base.resolve('/books'),
      headers: HttpHeaders({'Authorization': 'Bearer s3cr3t\u00a0'}),
    );
    await expectLater(
      transport().send(request),
      throwsA(
        isA<HttpTransportException>()
            .having((e) => e.isRetryable, 'retryable', isFalse)
            .having(
              (e) => '$e'.toLowerCase(),
              'text',
              allOf(contains('authorization'), isNot(contains('s3cr3t'))),
            ),
      ),
    );
    await eventually(() => accepted == 1 && open.isEmpty);
    expect(open, isEmpty);
    expect(lines, isEmpty);
  });

  test("a timeout of an upload's own source is that failure", () async {
    final stalled = StreamController<List<int>>();
    addTearDown(stalled.close);
    final request = HttpRequest(
      method: HttpMethod.post,
      url: base.resolve('/scans'),
      streamingBody: StreamingBody(stalled.stream.timeout(_shorter)),
    );
    await expectLater(
      transport().send(request),
      throwsA(
        isA<HttpTransportException>()
            .having((e) => e.isTimeout, 'timeout', isTrue)
            .having((e) => e.message, 'message', contains('request failed')),
      ),
    );
  });
}
