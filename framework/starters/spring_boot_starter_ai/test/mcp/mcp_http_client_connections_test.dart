// The Streamable HTTP transport of the MCP client on the platform's
// HttpTransport against a real server: a listen stream (a GET, or a
// 2026-07-28 subscriptions/listen) ends with close, and a request whose
// timeout runs out (a JSON body that trickles, an event stream without
// end) and a DELETE that never ends close their connections: the server's
// next writes fail.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

const _info = McpImplementation(name: 'shop', version: '1.0.0');

/// A server that opens a session on `initialize`, answers
/// `server/discover`, takes notifications, and writes [chunk] every few
/// milliseconds without end on the exchanges [endless] names (`GET`,
/// `DELETE` or a JSON-RPC method), as [contentType]; [broken] completes
/// when the client closed the connection of one of them: its response is
/// done (on Linux the writes after it are dropped without an error) or a
/// write fails (macOS).
final class _Server {
  _Server._(this._server, this.endless, this.contentType, this.chunk) {
    _server.listen(_handle);
  }

  static Future<_Server> start(
    Set<String> endless, {
    String contentType = 'text/event-stream',
    String chunk = ': ping\n\n',
  }) async => _Server._(
    await io.HttpServer.bind(io.InternetAddress.loopbackIPv4, 0),
    endless,
    contentType,
    chunk,
  );

  final io.HttpServer _server;
  final Set<String> endless;
  final String contentType;
  final String chunk;
  final opened = Completer<void>();
  final broken = Completer<void>();

  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}/mcp');

  Future<void> _handle(io.HttpRequest request) async {
    final response = request.response..bufferOutput = false;
    final message = request.method == 'POST'
        ? jsonDecode(await utf8.decodeStream(request)) as Map<String, Object?>
        : null;
    final method = message?['method'] as String? ?? request.method;
    if (endless.contains(method)) {
      response.headers.set('content-type', contentType);
      if (!opened.isCompleted) {
        opened.complete();
      }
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
          response.write(chunk);
        } on Object {
          timer.cancel();
          ended();
        }
      });
      return;
    }
    final result = switch (method) {
      'initialize' => {
        'protocolVersion': '2025-06-18',
        'capabilities': <String, Object?>{},
        'serverInfo': {'name': 'books', 'version': '1.0.0'},
      },
      'server/discover' => {
        'supportedVersions': ['2026-07-28'],
        'capabilities': <String, Object?>{},
      },
      _ => null,
    };
    if (result == null) {
      response.statusCode = message == null ? 200 : 202;
      await response.close();
      return;
    }
    response.headers
      ..set('content-type', 'application/json')
      ..set('mcp-session-id', 'shelf-1');
    response.write(
      jsonEncode({'jsonrpc': '2.0', 'id': message!['id'], 'result': result}),
    );
    await response.close();
  }

  Future<void> close() => _server.close(force: true);
}

// How long a test waits for the server to see what the client did: an
// upper bound under a loaded machine, not a measure of speed.
const _serverWait = Duration(seconds: 10);

void main() {
  for (final protocol in McpClientProtocol.values) {
    test('close ends the listen stream (${protocol.name}): its connection '
        'closes', () async {
      final modern = protocol == McpClientProtocol.modern;
      final server = await _Server.start({
        if (modern) 'subscriptions/listen' else 'GET',
      });
      addTearDown(server.close);
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          server.url,
          platformHttpTransport(),
          modern: modern,
          listen: true,
        ),
        clientInfo: _info,
        protocol: protocol,
        requestTimeout: const Duration(seconds: 2),
      );
      await books.initialize();
      await server.opened.future.timeout(_serverWait);
      await books.close();
      await server.broken.future.timeout(_serverWait);
    });
  }

  for (final (name, contentType, chunk) in [
    ('a JSON body that trickles', 'application/json', ' '),
    ('an event stream without end', 'text/event-stream', ': ping\n\n'),
  ]) {
    test('a request that times out on $name closes its connection', () async {
      final server = await _Server.start(
        {'tools/call'},
        contentType: contentType,
        chunk: chunk,
      );
      addTearDown(server.close);
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          server.url,
          platformHttpTransport(),
          modern: true,
        ),
        clientInfo: _info,
        protocol: McpClientProtocol.modern,
        requestTimeout: const Duration(milliseconds: 300),
      );
      addTearDown(books.close);
      await expectLater(
        books.callTool('find-book', const {}),
        throwsA(isA<TimeoutException>()),
      );
      await server.broken.future.timeout(_serverWait);
    });
  }

  test('a DELETE whose body never ends: close returns after '
      'request-timeout and closes its connection', () async {
    final server = await _Server.start(
      {'DELETE'},
      contentType: 'application/json',
      chunk: ' ',
    );
    addTearDown(server.close);
    final books = McpClient(
      'books',
      McpStreamableHttpClientTransport(server.url, platformHttpTransport()),
      clientInfo: _info,
      requestTimeout: const Duration(milliseconds: 300),
    );
    await books.initialize();
    final watch = Stopwatch()..start();
    await books.close();
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    await server.broken.future.timeout(_serverWait);
  });
}
