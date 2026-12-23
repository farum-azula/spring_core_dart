// HttpRequest.maxResponseBytes: `send` reads no more of a response than
// that and closes its connection, on the VM and with `fetch`:
//
//   dart test -p vm,node test/client/response_limit_test.dart
@TestOn('vm || node')
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

// Sends its port, then the path of each response its client gave up.
const _server = '''
import 'dart:async';
import 'dart:io';

import 'package:stream_channel/stream_channel.dart';

Future<void> hybridMain(StreamChannel<Object?> channel) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.autoCompress = false;
  server.listen((request) async {
    final path = request.uri.path;
    final response = request.response..bufferOutput = false;
    if (path == '/exact') {
      response.contentLength = 1000;
      response.add(List.filled(1000, 1));
      await response.close();
      return;
    }
    if (path == '/zipped') {
      final zipped = gzip.encode(List.filled(100000, 1));
      response.headers.set('Content-Encoding', 'gzip');
      response.contentLength = zipped.length;
      response.add(zipped);
      await response.close();
      return;
    }
    if (path == '/missing') {
      response.statusCode = 404;
      response.write('there is none');
      await response.close();
      return;
    }
    if (request.method == 'HEAD') {
      response.contentLength = 5000;
      await response.close();
      return;
    }
    var gone = false;
    void ended([Object? _]) {
      if (!gone) {
        gone = true;
        channel.sink.add(path);
      }
    }

    response.done.then(ended, onError: ended).ignore();
    if (path.endsWith('-redirect')) {
      response.statusCode = 302;
      response.headers.set('Location', '/exact');
    }
    if (path == '/declared' || path == '/stalled-redirect') {
      // The headers, then nothing; its socket shows the client gone.
      response.contentLength = 5000;
      final socket = await response.detachSocket();
      socket.listen((_) {}, onDone: ended, onError: ended);
      return;
    }
    if (path == '/endless-error') {
      response.statusCode = 500;
    }
    Timer.periodic(const Duration(milliseconds: 5), (timer) {
      if (gone) {
        timer.cancel();
        return;
      }
      try {
        response.add(List.filled(700, 1));
      } on Object {
        timer.cancel();
        ended();
      }
    });
  });
  channel.sink.add(server.port);
  await channel.stream.drain<void>();
  await server.close(force: true);
}
''';

void main() {
  late StreamQueue events;
  late Uri base;
  late HttpTransport transport;

  setUp(() async {
    final channel = spawnHybridCode(_server, stayAlive: true);
    addTearDown(channel.sink.close);
    events = StreamQueue(channel.stream);
    final port = await events.first;
    base = Uri.parse('http://127.0.0.1:$port');
    transport = platformHttpTransport();
    addTearDown(transport.close);
  });

  HttpRequest request(
    String path, {
    Object? limit = 1000,
    HttpMethod method = HttpMethod.get,
    HttpHeaders? headers,
  }) => HttpRequest(
    method: method,
    url: base.resolve(path),
    headers: headers,
    readTimeout: const Duration(seconds: 5),
    attributes: {HttpRequest.maxResponseBytesAttribute: ?limit},
  );

  final tooLarge = throwsA(
    isA<DataBufferLimitException>()
        .having((e) => e.limit, 'limit', 1000)
        .having((e) => e.message, 'message', contains('more than 1000 bytes')),
  );

  test('a body of the limit is read', () async {
    final response = await transport.send(request('/exact'));
    expect(response.bodyBytes, hasLength(1000));
  });

  test('a Content-Length over the limit fails before the body comes, the '
      'connection closed', () async {
    await expectLater(transport.send(request('/declared')), tooLarge);
    expect(await events.next, '/declared');
  });

  test('a body over the limit fails where it passes it, the connection '
      'closed', () async {
    await expectLater(transport.send(request('/endless')), tooLarge);
    expect(await events.next, '/endless');
  });

  test('the body of an error status is cut at the limit, the connection '
      'closed', () async {
    final response = await transport.send(request('/endless-error'));
    expect(response.statusCode, 500);
    expect(response.bodyBytes, hasLength(1000));
    expect(await events.next, '/endless-error');
  });

  test('a compressed body counts as it is read', () async {
    await expectLater(transport.send(request('/zipped')), tooLarge);
    final whole = await transport.send(request('/zipped', limit: 100000));
    expect(whole.bodyBytes, hasLength(100000));
  });

  test('the limit may be a DataSize', () async {
    const size = DataSize.ofBytes(1000);
    await expectLater(
      transport.send(request('/declared', limit: size)),
      tooLarge,
    );
    expect(await events.next, '/declared');
    final whole = await transport.send(
      request('/exact', limit: const DataSize.ofBytes(-1)),
    );
    expect(whole.bodyBytes, hasLength(1000));
  });

  test('a negative limit is none', () async {
    final whole = await transport.send(request('/exact', limit: -1));
    expect(whole.bodyBytes, hasLength(1000));
    final missing = await transport.send(request('/missing', limit: -1));
    expect(missing.statusCode, 404);
    expect(missing.bodyText, 'there is none');
  });

  for (final path in ['/endless-redirect', '/stalled-redirect']) {
    test('the body of a redirect that is followed is not waited for: '
        '$path', () async {
      final response = await transport
          .send(request(path))
          .timeout(const Duration(seconds: 4));
      expect(response.bodyBytes, hasLength(1000));
    });

    // One without credentials is followed by the `fetch` of node, which
    // keeps the connection of an endless one open before node 26.
    test('its connection is closed when the transport follows it: '
        '$path', () async {
      final response = await transport
          .send(
            request(
              path,
              headers: HttpHeaders({'Authorization': 'Bearer s3cr3t'}),
            ),
          )
          .timeout(const Duration(seconds: 4));
      expect(response.bodyBytes, hasLength(1000));
      expect(await events.next, path);
    });
  }

  test('the answer to a HEAD has no body to refuse', () async {
    final response = await transport.send(
      request('/declared', method: HttpMethod.head),
    );
    expect(response.statusCode, 200);
    expect(response.headers['Content-Length'], '5000');
    expect(response.bodyBytes, isEmpty);
  });

  test('a stream has no limit: its caller reads it', () async {
    final response = await transport.stream(request('/endless'));
    var read = 0;
    await for (final chunk in response.body) {
      read += chunk.length;
      if (read > 3000) {
        break;
      }
    }
    expect(read, greaterThan(3000));
    expect(await events.next, '/endless');
  });

  group('StreamedHttpResponse.read', () {
    StreamedHttpResponse streamed(
      int status,
      Stream<List<int>> body, {
      Duration? readTimeout,
    }) => StreamedHttpResponse(
      status,
      body: body,
      request: HttpRequest(
        method: HttpMethod.get,
        url: Uri.parse('https://cdn.neon.books/scan?token=s3cr3t'),
        readTimeout: readTimeout,
        attributes: const {HttpRequest.maxResponseBytesAttribute: 10},
      ),
    );

    test('stops at the limit of its request', () async {
      final chunks = [Uint8List(6), Uint8List(6), Uint8List(6)];
      await expectLater(
        streamed(200, Stream.fromIterable(chunks)).read(),
        throwsA(
          isA<DataBufferLimitException>().having(
            (e) => e.message,
            'message',
            'the response to GET https://cdn.neon.books/scan?token=****** '
                'has more than 10 bytes',
          ),
        ),
      );
      final error = await streamed(404, Stream.fromIterable(chunks)).read();
      expect(error.bodyBytes, hasLength(10));
    });

    test('gives up when the body is quiet for the read timeout', () async {
      var cancelled = false;
      final body = StreamController<List<int>>(
        onCancel: () => cancelled = true,
      )..add([1]);
      await expectLater(
        streamed(
          500,
          body.stream,
          readTimeout: const Duration(milliseconds: 50),
        ).read(),
        throwsA(
          isA<HttpTransportException>()
              .having((e) => e.isTimeout, 'timeout', isTrue)
              .having(
                (e) => e.message,
                'message',
                'no data within 50 ms (read timeout)',
              ),
        ),
      );
      expect(cancelled, isTrue);
    });

    test('gives up on a generator that waits for good', () async {
      Stream<List<int>> body() async* {
        yield [1];
        await Completer<void>().future;
      }

      await expectLater(
        streamed(
          200,
          body(),
          readTimeout: const Duration(milliseconds: 50),
        ).read().timeout(const Duration(seconds: 4)),
        throwsA(isA<HttpTransportException>()),
      );
    });
  });

  test('a mock keeps to the limit too', () async {
    final mock = MockHttpTransport()
      ..when(HttpMethod.get, '/scan').respond(200, bytes: Uint8List(1001));
    await expectLater(mock.send(request('/scan')), tooLarge);
  });

  test('a mock answers, refuses and times out on the fake clock of a widget '
      'test', () {
    fakeAsync((async) {
      final mock = MockHttpTransport()
        ..when(HttpMethod.get, '/page').respond(200, bytes: Uint8List(10))
        ..when(HttpMethod.get, '/scan').respond(200, bytes: Uint8List(1001))
        ..when(HttpMethod.get, '/slow').respondStream(
          200,
          () => StreamController<List<int>>().stream,
        );
      final results = <String, Object>{};
      for (final path in ['/page', '/scan', '/slow']) {
        unawaited(
          mock
              .send(request(path))
              .then<Object>(
                (response) => response.bodyBytes.length,
                onError: (Object error) => error,
              )
              .then((result) => results[path] = result),
        );
      }
      async.flushMicrotasks();
      expect(results, {'/page': 10, '/scan': isA<DataBufferLimitException>()});
      async.elapse(const Duration(seconds: 5));
      expect(results['/slow'], isA<HttpTransportException>());
      expect(async.pendingTimers, isEmpty);
    });
  });
}

/// The events of a stream, one at a time.
final class StreamQueue {
  StreamQueue(Stream<Object?> stream) : _events = StreamIterator(stream);

  final StreamIterator<Object?> _events;

  /// The first one, however long the server takes to start.
  Future<Object?> get first => _event(_events.moveNext());

  Future<Object?> get next =>
      _event(_events.moveNext().timeout(const Duration(seconds: 10)));

  Future<Object?> _event(Future<bool> moved) async {
    final more = await moved;
    return more ? _events.current : throw StateError('no more events');
  }
}
