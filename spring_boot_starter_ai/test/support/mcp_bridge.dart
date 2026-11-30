import 'dart:async';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

/// An HttpTransport that answers with an MCP server's HandlerMapping, as
/// the web starter would, without a network; it keeps the requests.
final class McpServerBridge implements HttpTransport {
  /// The bridge to [mapping].
  McpServerBridge(this.mapping);

  /// The server's transport.
  final HandlerMapping mapping;

  /// The requests sent, in order.
  final requests = <HttpRequest>[];

  /// The answers' statuses, in the order of [requests].
  final statuses = <int>[];

  @override
  Future<HttpResponse> send(HttpRequest request) async =>
      await (await stream(request)).read();

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) async {
    requests.add(request);
    final server = MockServerHttpRequest(
      request.method,
      '${request.url}',
      headers: HttpHeaders(request.headers.toMap()),
    );
    if (request.body case final body?) {
      server.setBody(body);
    }
    final response = MockServerHttpResponse();
    final handler = await mapping.getHandler(server);
    if (handler == null) {
      statuses.add(404);
      return StreamedHttpResponse(
        HttpStatusCode.valueOf(404),
        body: const Stream.empty(),
        request: request,
      );
    }
    final body = StreamController<List<int>>();
    final chunks = response.chunks.listen(body.add);
    unawaited(request.abort?.then((_) => response.disconnect()));
    final handled = handler.handle(server, response).whenComplete(() async {
      await chunks.cancel();
      await body.close();
    });
    await Future.any([response.committed, handled]);
    statuses.add(response.statusCode);
    return StreamedHttpResponse(
      HttpStatusCode.valueOf(response.statusCode),
      headers: response.headers.copy(),
      body: body.stream,
      request: request,
    );
  }

  @override
  void close() {}
}
