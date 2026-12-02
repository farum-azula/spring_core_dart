import 'dart:async';
import 'dart:io' as io;

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

/// An MCP server's HTTP transport (a `HandlerMapping`) on a `dart:io`
/// server of a free port of the loopback: each request read from its
/// socket, answered by the transport's handler as the web starter would,
/// and the answer (its status, headers and body, an event stream as it is
/// written) sent back on the socket. [url] is its endpoint once started.
final class McpSocketServer {
  McpSocketServer._(this._server, this._mapping, this.endpoint) {
    _server.listen((request) => unawaited(_handle(request)));
  }

  /// Starts the server of [mapping] at [endpoint].
  static Future<McpSocketServer> start(
    HandlerMapping mapping, {
    String endpoint = '/mcp',
  }) async => McpSocketServer._(
    await io.HttpServer.bind(io.InternetAddress.loopbackIPv4, 0),
    mapping,
    endpoint,
  );

  final io.HttpServer _server;
  final HandlerMapping _mapping;

  /// The path of the endpoint.
  final String endpoint;

  /// The endpoint's URL.
  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}$endpoint');

  Future<void> _handle(io.HttpRequest socket) async {
    final headers = HttpHeaders();
    socket.headers.forEach((name, values) {
      for (final value in values) {
        headers.add(name, value);
      }
    });
    final request = MockServerHttpRequest(
      HttpMethod.parse(socket.method),
      '${socket.requestedUri}',
      headers: headers,
    );
    final body = await socket.fold<List<int>>(
      [],
      (all, chunk) => all..addAll(chunk),
    );
    if (body.isNotEmpty) {
      request.setBody(body);
    }
    final reply = socket.response..bufferOutput = false;
    final handler = await _mapping.getHandler(request);
    if (handler == null) {
      reply.statusCode = 404;
      await reply.close();
      return;
    }
    final response = MockServerHttpResponse();
    final handled = handler.handle(request, response);
    await Future.any([response.committed, handled]);
    reply.statusCode = response.statusCode;
    for (final name in response.headers.names) {
      for (final value in response.headers.getAll(name)) {
        reply.headers.add(name, value);
      }
    }
    unawaited(
      reply.done.then<void>(
        (_) => response.disconnect(),
        onError: (Object _) => response.disconnect(),
      ),
    );
    try {
      await response.chunks.forEach(reply.add);
      await handled;
      await reply.close();
    } on Object {
      // The client went away.
    }
  }

  /// Stops the server.
  Future<void> stop() => _server.close(force: true);
}
