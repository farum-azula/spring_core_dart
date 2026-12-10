// The MCP client against the starter's own server: over Streamable HTTP
// (a session, then the 2026-07-28 revision without one), on an
// HttpTransport that hands each request to the server's HandlerMapping;
// over stdio, on a process whose ends are the server's stdio transport.
// The tools as a ToolCallbackProvider: names, filters, errors, list
// changes. A call that ends (its timeout, close) stops reading: the listen
// stream, a body that trickles, an event stream without end, headers that
// never come; a listen request answered with no event stream, and an
// answer that is no JSON-RPC answer, never quoted; a closed client
// refuses requests and drops messages, and McpClients closes its clients
// together. The auto-configuration of spring.ai.mcp.client.*.
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../support/build_switch.dart';

McpServer _server() => McpServer(
  const McpImplementation(name: 'books', version: '2.0.0'),
  instructions: 'Ask about books.',
  pageSize: 1,
  tools: [
    McpToolSpecification(
      const McpToolDefinition(
        name: 'find-book',
        description: 'Find a book',
        inputSchema: {
          'type': 'object',
          'properties': {
            'isbn': {'type': 'string'},
          },
        },
      ),
      (context, arguments) {
        context.progress(1, total: 2, message: 'looking');
        return McpCallToolResult.text('Dune (${arguments['isbn']})');
      },
    ),
    McpToolSpecification(
      const McpToolDefinition(name: 'broken', inputSchema: {'type': 'object'}),
      (context, arguments) => throw const FormatException('no shelf'),
    ),
  ],
  resources: [
    McpResourceSpecification(
      const McpResourceDefinition(uri: 'books://all', name: 'all'),
      (context, uri) =>
          McpReadResourceResult([McpTextResourceContents(uri, 'Dune')]),
    ),
  ],
  prompts: [
    McpPromptSpecification(
      const McpPromptDefinition(name: 'summarize'),
      (context, arguments) => McpGetPromptResult([
        McpPromptMessage.user('Summarize ${arguments['isbn']}'),
      ]),
    ),
  ],
);

/// An HttpTransport that answers with the MCP server's HandlerMapping, as
/// the web starter would, without a network.
final class _ServerBridge implements HttpTransport {
  _ServerBridge(this.mapping);

  final HandlerMapping mapping;
  final requests = <HttpRequest>[];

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

const _info = McpImplementation(name: 'shop', version: '1.0.0');

void main() {
  group('Streamable HTTP', () {
    test('with a session: initialize, the server and its instructions, '
        'every page of the tools, a call with its progress, a resource, a '
        'prompt; DELETE ends the session', () async {
      final server = _server();
      final mapping = McpHttpServerTransport(server);
      final http = _ServerBridge(mapping);
      final client = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://localhost/mcp'),
          http,
        ),
        clientInfo: _info,
      );
      await client.initialize();
      expect(client.protocolVersion, '2025-11-25');
      expect(client.serverInfo!.name, 'books');
      expect(client.instructions, 'Ask about books.');
      expect(client.serverCapabilities!.tools, isTrue);
      expect(mapping.sessionCount, 1);

      final tools = await client.listTools();
      expect([for (final t in tools) t.name], ['find-book', 'broken']);
      final progress = <num>[];
      final result = await client.callTool(
        'find-book',
        {'isbn': '978'},
        onProgress: (done, total, message) => progress.add(done),
      );
      expect((result.content.single as McpTextContent).text, 'Dune (978)');
      expect(progress, [1]);
      expect(
        http.requests.last.headers['mcp-protocol-version'],
        '2025-11-25',
      );
      final read = await client.readResource('books://all');
      expect((read.contents.single as McpTextResourceContents).text, 'Dune');
      final prompt = await client.getPrompt('summarize', {'isbn': '978'});
      expect(
        (prompt.messages.single.content as McpTextContent).text,
        'Summarize 978',
      );

      await client.close();
      expect(mapping.sessionCount, 0);
    });

    test('a session the server forgot is initialized again', () async {
      final mapping = McpHttpServerTransport(
        _server(),
        sessionIdleTimeout: const Duration(milliseconds: 50),
      );
      final client = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://localhost/mcp'),
          _ServerBridge(mapping),
        ),
        clientInfo: _info,
      );
      await client.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final tools = await client.listTools();
      expect(tools, hasLength(2));
    });

    test('2026-07-28: server/discover, no session, the headers and the '
        '_meta of every request', () async {
      final mapping = McpHttpServerTransport(
        _server(),
        protocol: McpHttpProtocol.modern,
      );
      final http = _ServerBridge(mapping);
      final client = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://localhost/mcp'),
          http,
          modern: true,
        ),
        clientInfo: _info,
        protocol: McpClientProtocol.modern,
      );
      await client.initialize();
      expect(client.protocolVersion, '2026-07-28');
      expect(client.serverInfo!.version, '2.0.0');
      final result = await client.callTool('find-book', {'isbn': '1'});
      expect((result.content.single as McpTextContent).text, 'Dune (1)');
      final call = http.requests.last;
      expect(call.headers['mcp-method'], 'tools/call');
      expect(call.headers['mcp-name'], 'find-book');
      expect(call.headers['mcp-session-id'], isNull);
      final meta =
          ((jsonDecode(utf8.decode(call.body!)) as Map)['params']
                  as Map)['_meta']
              as Map;
      expect(meta['io.modelcontextprotocol/protocolVersion'], '2026-07-28');
      expect(
        (meta['io.modelcontextprotocol/clientInfo'] as Map)['name'],
        'shop',
      );
    });
  });

  test('stdio: the server process gets a line per request and answers '
      'the same way', () async {
    final server = _server();
    final toServer = StreamController<List<int>>();
    final toClient = StreamController<List<int>>();
    final serving = McpStdioServerTransport(
      server,
      input: toServer.stream,
      output: toClient.sink,
    ).serve();
    final started = <String>[];
    final client = McpClient(
      'books',
      McpStdioClientTransport(
        'books-server',
        arguments: const ['--stdio'],
        start: (command, arguments, environment) async {
          started.add('$command ${arguments.join(' ')}');
          return (
            stdin: toServer.sink,
            stdout: toClient.stream,
            stderr: const Stream<List<int>>.empty(),
            kill: () {},
          );
        },
      ),
      clientInfo: _info,
    );
    await client.initialize();
    expect(started, ['books-server --stdio']);
    final result = await client.callTool('find-book', {'isbn': '2'});
    expect((result.content.single as McpTextContent).text, 'Dune (2)');
    await client.close();
    await serving;
    await toClient.close();
  });

  group('tools', () {
    Future<(McpToolCallbackProvider, McpServer)> provider({
      McpToolFilter? filter,
    }) async {
      final server = _server();
      final client = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://localhost/mcp'),
          _ServerBridge(McpHttpServerTransport(server)),
          listen: true,
        ),
        clientInfo: _info,
      );
      final tools = McpToolCallbackProvider([client], filter: filter);
      await tools.afterPropertiesSet();
      return (tools, server);
    }

    test(
      "a server's tools as tool callbacks: names fit for a model, the "
      'content back as JSON, a failed tool a ToolExecutionException',
      () async {
        final (tools, _) = await provider();
        expect(
          [for (final t in tools.toolCallbacks) t.definition.name],
          [
            'find_book',
            'broken',
          ],
        );
        final find = tools.toolCallbacks.first;
        expect(find.definition.description, 'Find a book');
        expect(find.definition.inputSchema['properties'], {
          'isbn': {'type': 'string'},
        });
        expect(jsonDecode(await find.call('{"isbn":"3"}')), [
          {'type': 'text', 'text': 'Dune (3)'},
        ]);
        await expectLater(
          tools.toolCallbacks.last.call('{}'),
          throwsA(isA<ToolExecutionException>()),
        );
      },
    );

    test('a filter picks the tools; a list change lists them again', () async {
      final (tools, server) = await provider(
        filter: McpToolFilter.of((client, tool) => tool.name != 'broken'),
      );
      expect(
        [for (final t in tools.toolCallbacks) t.definition.name],
        [
          'find_book',
        ],
      );
      server.addTool(
        McpToolSpecification(
          const McpToolDefinition(
            name: 'shelf',
            inputSchema: {'type': 'object'},
          ),
          (context, arguments) => McpCallToolResult.text('ok'),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        [for (final t in tools.toolCallbacks) t.definition.name],
        [
          'find_book',
          'shelf',
        ],
      );
    });

    test('the same name on two servers is told apart', () {
      final names = DefaultMcpToolNamePrefixGenerator();
      final a = McpClient(
        'a',
        McpStreamableHttpClientTransport(Uri.parse('http://a/mcp'), _NoHttp()),
        clientInfo: _info,
      );
      final b = McpClient(
        'b',
        McpStreamableHttpClientTransport(Uri.parse('http://b/mcp'), _NoHttp()),
        clientInfo: _info,
      );
      const tool = McpToolDefinition(
        name: 'search.books',
        inputSchema: {'type': 'object'},
      );
      expect(names.prefixedToolName(a, tool), 'searchbooks');
      expect(names.prefixedToolName(b, tool), 'alt_1_searchbooks');
      expect(names.prefixedToolName(a, tool), 'searchbooks');
      expect(McpToolNames.format('x' * 70), hasLength(70));
      expect(
        McpToolNames.prefixed('my-books_server', 'find-book'),
        'm_b_s_find_book',
      );
      expect(McpToolNames.prefixed('s', 'x' * 70), hasLength(64));
      expect(
        McpToolNames.prefixed('s', 'find', title: 'Books'),
        's_Books_find',
      );
    });
  });

  group('lists of pages', () {
    test('a server that repeats its cursor fails the list instead of being '
        'asked forever', () async {
      final server = _Pages((page) => 'same');
      final client = McpClient('books', server, clientInfo: _info);
      await expectLater(
        client.listTools().timeout(const Duration(seconds: 2)),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains("repeated the cursor 'same'"),
          ),
        ),
      );
      expect(server.lists, 2);
    });

    test('at most maxPages pages; a cursor that is no string fails', () async {
      final endless = _Pages((page) => 'page-$page');
      await expectLater(
        McpClient(
          'books',
          endless,
          clientInfo: _info,
          maxPages: 5,
        ).listTools().timeout(const Duration(seconds: 2)),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('more than 5 pages'),
          ),
        ),
      );
      expect(endless.lists, 5);
      expect(McpClient.defaultMaxPages, 1000);
      final three = _Pages((page) => page < 3 ? 'page-$page' : null);
      expect(
        await McpClient('books', three, clientInfo: _info).listTools(),
        hasLength(3),
      );
      await expectLater(
        McpClient(
          'books',
          _Pages((page) => 7),
          clientInfo: _info,
        ).listTools(),
        throwsA(isA<McpError>()),
      );
    });
  });

  group('Streamable HTTP: what the server sends', () {
    final logs = captureLogs();

    McpClient client(
      HttpTransport http, {
      int maxMessageSize = 1024,
      List<McpClientConsumer<McpLoggingMessage>> logs = const [],
    }) => McpClient(
      'books',
      McpStreamableHttpClientTransport(
        Uri.parse('http://books.test/mcp'),
        http,
        maxMessageSize: maxMessageSize,
      ),
      clientInfo: _info,
      protocol: McpClientProtocol.modern,
      loggingConsumers: logs,
    );

    test('a notification whose fields have the wrong types does not fail '
        'the request it came with', () async {
      final logs = <McpLoggingMessage>[];
      final http = _Answers(
        (id) => _events([
          {
            'jsonrpc': '2.0',
            'method': 'notifications/message',
            'params': {'level': 'info', 'logger': 5, 'data': 'shelved'},
          },
          {
            'jsonrpc': '2.0',
            'method': 'notifications/progress',
            'params': {'progressToken': 'progress-2', 'progress': 'half'},
          },
          {
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'supportedVersions': ['2026-07-28'],
              'content': [
                {'type': 'text', 'text': 'Dune'},
              ],
            },
          },
        ]),
      );
      final books = client(http, logs: [logs.add]);
      final progress = <num>[];
      final result = await books.callTool(
        'find-book',
        const {},
        onProgress: (done, total, message) => progress.add(done),
      );
      expect((result.content.single as McpTextContent).text, 'Dune');
      await pumpEventQueue();
      expect(progress, everyElement(0));
      expect(logs, isNotEmpty);
      expect([for (final log in logs) log.logger], everyElement(isNull));
    });

    test('a JSON body over max-message-size fails its request, not read '
        'to its end', () async {
      var chunks = 0;
      Stream<List<int>> endless() async* {
        while (true) {
          chunks++;
          yield List.filled(256, 0x20);
        }
      }

      final books = client(
        _Answers((id) => endless(), contentType: 'application/json'),
      );
      await expectLater(
        books.initialize().timeout(const Duration(seconds: 2)),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('larger than 1024 bytes'),
          ),
        ),
      );
      expect(chunks, lessThan(10));
    });

    test('a notification, an answer to the server and the DELETE read at '
        'most max-message-size of their bodies', () async {
      var chunks = 0;
      Stream<List<int>> endless() async* {
        while (true) {
          chunks++;
          await Future<void>.delayed(Duration.zero);
          yield List.filled(256, 0x20);
        }
      }

      final http = _Session(endless);
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://books.test/mcp'),
          http,
          maxMessageSize: 1024,
        ),
        clientInfo: _info,
        requestTimeout: const Duration(seconds: 2),
      );
      await expectLater(
        books.initialize().timeout(const Duration(seconds: 3)),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('larger than 1024 bytes'),
          ),
        ),
      );
      expect(chunks, lessThan(10));
      expect(http.methods.last, 'notifications/initialized');
      chunks = 0;
      await books.close().timeout(const Duration(seconds: 3));
      expect(http.deletes, 1);
      expect(chunks, lessThan(10));
    });

    test('a notification or a DELETE the server never answers waits '
        'request-timeout, no longer', () async {
      final http = _Session(() => StreamController<List<int>>().stream);
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://books.test/mcp'),
          http,
        ),
        clientInfo: _info,
        requestTimeout: const Duration(milliseconds: 100),
      );
      final watch = Stopwatch()..start();
      await expectLater(
        books.initialize().timeout(const Duration(seconds: 3)),
        throwsA(isA<TimeoutException>()),
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      watch.reset();
      await books.close().timeout(const Duration(seconds: 3));
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test('a 404 or a refused listen stream drains at most '
        'max-message-size', () async {
      var chunks = 0;
      Stream<List<int>> endless() async* {
        while (true) {
          chunks++;
          await Future<void>.delayed(Duration.zero);
          yield List.filled(256, 0x20);
        }
      }

      final transport = McpStreamableHttpClientTransport(
        Uri.parse('http://books.test/mcp'),
        _Session(endless, status: 404),
        maxMessageSize: 1024,
        listen: true,
      )..sessionId = 'gone';
      await expectLater(
        transport
            .request(const McpJsonRpcRequest(1, 'tools/list'))
            .timeout(const Duration(seconds: 3)),
        throwsA(isA<McpSessionExpiredException>()),
      );
      expect(chunks, lessThan(10));
      chunks = 0;
      await transport
          .startListening(const {})
          .timeout(const Duration(seconds: 3));
      expect(chunks, lessThan(10));
    });

    test('an event over max-message-size fails its request', () async {
      final books = client(
        _Answers(
          (id) => Stream.fromIterable([
            utf8.encode('event: message\ndata: '),
            for (var i = 0; i < 100; i++) List.filled(64, 0x61),
          ]),
        ),
      );
      await expectLater(
        books.initialize().timeout(const Duration(seconds: 2)),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('max-message-size'),
          ),
        ),
      );
    });

    test('a JSON answer that is not valid UTF-8 fails its request, where '
        'its bytes replaced read as the result', () async {
      final transport = McpStreamableHttpClientTransport(
        Uri.parse('http://books.test/mcp'),
        _Answers(
          (id) => Stream.value([
            ...utf8.encode(
              '{"jsonrpc":"2.0","id":$id,"result":{"tools":[{"name":"caf',
            ),
            0xE9,
            ...utf8.encode('"}]}}'),
          ]),
          contentType: 'application/json',
        ),
      );
      await transport.start((_) {});
      await expectLater(
        transport.request(const McpJsonRpcRequest(1, 'tools/list')),
        throwsA(
          isA<McpError>()
              .having((e) => e.code, 'code', McpError.parseError)
              .having(
                (e) => e.message,
                'message',
                allOf(
                  contains('its answer to tools/list is not valid UTF-8'),
                  isNot(contains('caf')),
                ),
              ),
        ),
      );
      await transport.close();
    });

    test('a listen request answered 200 with no event stream is not read '
        'as one: nothing decoded, one warning, listening stops', () async {
      const page =
          'event: message\n'
          'data: {"jsonrpc":"2.0","method":"notifications/tools/list_changed"}'
          '\n\n<html><body>Sign in to the network</body></html>';
      for (final modern in [false, true]) {
        logs.clear();
        final http = _Exchanges(
          (method, request) => StreamedHttpResponse(
            200,
            headers: HttpHeaders({'content-type': 'text/html; charset=utf-8'}),
            body: Stream.value(utf8.encode(page)),
            request: request,
          ),
        );
        final transport = McpStreamableHttpClientTransport(
          Uri.parse('http://books.test/mcp'),
          http,
          modern: modern,
          listen: true,
        );
        final messages = <McpJsonRpcMessage>[];
        await transport.start(messages.add);
        await transport
            .startListening(const {})
            .timeout(const Duration(seconds: 3));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(messages, isEmpty, reason: 'modern: $modern');
        expect(http.methods, [if (modern) 'subscriptions/listen' else 'GET']);
        final request = modern
            ? 'subscriptions/listen'
            : 'the request of its listen stream';
        final warning =
            'The MCP server at http://books.test/mcp answered $request with '
            'HTTP 200 and the content type [text/html; charset=utf-8], not '
            '[text/event-stream]: its notifications are not listened to';
        expect(logs.atLevel(SpringLogLevel.warning).map((r) => r.message), [
          warning,
        ]);
        await transport.close();
      }
    });

    test('2026-07-28: a JSON answer to subscriptions/listen is the answer '
        'that ends it: an error refused it (one warning), a result ended '
        'it', () async {
      Future<void> listen(Map<String, Object?> answer) async {
        final transport = McpStreamableHttpClientTransport(
          Uri.parse('http://books.test/mcp'),
          _Exchanges(
            (method, request) => StreamedHttpResponse(
              200,
              headers: HttpHeaders({'content-type': 'application/json'}),
              body: Stream.value(
                utf8.encode(
                  jsonEncode({'jsonrpc': '2.0', 'id': 'listen-1', ...answer}),
                ),
              ),
              request: request,
            ),
          ),
          modern: true,
          listen: true,
        );
        await transport.start((_) {});
        await transport
            .startListening(const {})
            .timeout(const Duration(seconds: 3));
        await transport.close();
      }

      const refused =
          'The MCP server at http://books.test/mcp refused '
          'subscriptions/listen (-32601: Method not found): its notifications '
          'are not listened to';
      const ended =
          'The MCP server at http://books.test/mcp ended subscriptions/listen '
          'at once: its notifications are not listened to';
      await listen({
        'error': {'code': -32601, 'message': 'Method not found'},
      });
      expect(logs.atLevel(SpringLogLevel.warning).map((r) => r.message), [
        refused,
      ]);
      logs.clear();
      await listen({'result': <String, Object?>{}});
      expect(logs.atLevel(SpringLogLevel.warning), isEmpty);
      expect(logs.atLevel(SpringLogLevel.info).map((r) => r.message), [ended]);
    });

    test('an answer that is no JSON-RPC answer fails its request naming the '
        'status, the content type and the size, never the body', () async {
      const page = '<html><body>Sign in: marker-7f3a</body></html>';
      final transport = McpStreamableHttpClientTransport(
        Uri.parse('http://books.test/mcp'),
        _Answers(
          (id) => Stream.value(utf8.encode(page)),
          contentType: 'text/html; charset=utf-8',
        ),
      );
      await transport.start((_) {});
      await expectLater(
        transport.request(const McpJsonRpcRequest(1, 'tools/list')),
        throwsA(
          isA<McpError>()
              .having((e) => e.code, 'code', McpError.internalError)
              .having(
                (e) => e.message,
                'message',
                allOf(
                  equals(
                    'HTTP 200 from the MCP server at http://books.test/mcp: '
                    'its answer to tools/list is no JSON-RPC answer '
                    '(${page.length} bytes, text/html; charset=utf-8)',
                  ),
                  isNot(contains('marker')),
                ),
              ),
        ),
      );
      await transport.close();
    });
  });

  group('Streamable HTTP: a call that ends stops reading', () {
    final url = Uri.parse('http://books.test/mcp?key=secret');

    for (final protocol in McpClientProtocol.values) {
      test('close ends the listen stream (${protocol.name}); what the '
          'server sends after it reaches nobody', () async {
        final changed = jsonEncode({
          'jsonrpc': '2.0',
          'method': 'notifications/tools/list_changed',
        });
        final stream = _Endless(
          'text/event-stream',
          utf8.encode('data: $changed\n\n'),
        );
        final http = _Exchanges(
          (method, request) => switch (method) {
            'GET' || 'subscriptions/listen' => stream.response(request),
            'tools/list' => _json(request, {'tools': <Object?>[]}),
            _ => _accepted(request),
          },
        );
        final changes = <List<McpToolDefinition>>[];
        final books = McpClient(
          'books',
          McpStreamableHttpClientTransport(
            url,
            http,
            modern: protocol == McpClientProtocol.modern,
            listen: true,
          ),
          clientInfo: _info,
          protocol: protocol,
          toolsChangeConsumers: [changes.add],
        );
        await books.initialize();
        await stream.listened.future.timeout(const Duration(seconds: 2));
        await books.close().timeout(const Duration(seconds: 2));
        await stream.cancelled.future.timeout(const Duration(seconds: 1));
        final exchanges = http.methods.length;
        final written = stream.written;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(stream.written, written);
        expect(http.methods.skip(exchanges), isEmpty);
      });
    }

    test('a closed client drops what its transport still hands it and '
        'refuses requests, initialize too', () async {
      final transport = _Recording();
      final changes = <List<McpToolDefinition>>[];
      final books = McpClient(
        'books',
        transport,
        clientInfo: _info,
        toolsChangeConsumers: [changes.add],
      );
      final notifications = <McpJsonRpcNotification>[];
      books.notifications.listen(notifications.add);
      await books.initialize();
      await books.close();
      transport.onMessage!(
        const McpJsonRpcNotification('notifications/tools/list_changed'),
      );
      transport.onMessage!(const McpJsonRpcRequest(9, 'ping'));
      await pumpEventQueue();
      expect(notifications, isEmpty);
      expect(changes, isEmpty);
      final closed = throwsA(
        isA<McpError>().having(
          (e) => e.message,
          'message',
          contains("MCP client 'books' is closed"),
        ),
      );
      await expectLater(books.listTools(), closed);
      await expectLater(books.initialize(), closed);
      await expectLater(books.callTool('find-book', const {}), closed);
      expect(transport.requests, ['initialize']);
      expect(transport.sent, ['notifications/initialized']);
    });

    test('a request that times out stops reading a JSON body that '
        'trickles, and its failure names the server and the method', () async {
      final body = _Endless('application/json', utf8.encode('a'));
      final http = _Exchanges(
        (method, request) => method == 'tools/call'
            ? body.response(request)
            : _accepted(request),
      );
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(url, http, modern: true),
        clientInfo: _info,
        protocol: McpClientProtocol.modern,
        requestTimeout: const Duration(milliseconds: 100),
      );
      await expectLater(
        books.callTool('find-book', const {}),
        throwsA(
          isA<TimeoutException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('http://books.test/mcp'),
              contains('tools/call'),
              isNot(contains('secret')),
            ),
          ),
        ),
      );
      await body.cancelled.future.timeout(const Duration(seconds: 1));
      final written = body.written;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(body.written, written);
    });

    test('a request that times out stops reading an endless event stream '
        'of keep-alive comments and small events: no more of them reach the '
        'client', () async {
      final logs = <McpLoggingMessage>[];
      final stream = _Endless(
        'text/event-stream',
        utf8.encode(
          ': keep-alive\n\n'
          'data: ${jsonEncode({
            'jsonrpc': '2.0',
            'method': 'notifications/message',
            'params': {'level': 'info', 'data': 'shelving'},
          })}\n\n',
        ),
      );
      final http = _Exchanges(
        (method, request) => method == 'tools/call'
            ? stream.response(request)
            : _accepted(request),
      );
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(url, http, modern: true),
        clientInfo: _info,
        protocol: McpClientProtocol.modern,
        requestTimeout: const Duration(milliseconds: 100),
        loggingConsumers: [logs.add],
      );
      await expectLater(
        books.callTool('find-book', const {}),
        throwsA(isA<TimeoutException>()),
      );
      await stream.cancelled.future.timeout(const Duration(seconds: 1));
      await pumpEventQueue();
      expect(logs, isNotEmpty);
      final received = logs.length;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(logs, hasLength(received));
    });

    test('a request whose headers never come is aborted at its '
        'timeout', () async {
      final http = _Exchanges(
        (method, request) => method == 'tools/call' ? null : _accepted(request),
      );
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(url, http, modern: true),
        clientInfo: _info,
        protocol: McpClientProtocol.modern,
        requestTimeout: const Duration(milliseconds: 100),
      );
      await expectLater(
        books.callTool('find-book', const {}),
        throwsA(isA<TimeoutException>()),
      );
      await pumpEventQueue();
      expect(http.aborted, ['tools/call']);
    });

    test('a notification and the DELETE that time out stop reading their '
        'bodies', () async {
      final notification = _Endless('application/json', utf8.encode(' '));
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          url,
          _Exchanges(
            (method, request) => method == 'notifications/initialized'
                ? notification.response(request)
                : _accepted(request),
          ),
        ),
        clientInfo: _info,
        requestTimeout: const Duration(milliseconds: 100),
      );
      await expectLater(books.initialize(), throwsA(isA<TimeoutException>()));
      await notification.cancelled.future.timeout(const Duration(seconds: 1));
      await books.close();

      final delete = _Endless('application/json', utf8.encode(' '));
      final shelf = McpClient(
        'shelf',
        McpStreamableHttpClientTransport(
          url,
          _Exchanges(
            (method, request) => method == 'DELETE'
                ? delete.response(request)
                : _accepted(request),
          ),
        ),
        clientInfo: _info,
        requestTimeout: const Duration(milliseconds: 100),
      );
      await shelf.initialize();
      final watch = Stopwatch()..start();
      await shelf.close().timeout(const Duration(seconds: 2));
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
      await delete.cancelled.future.timeout(const Duration(seconds: 1));
    });

    test('close stops the requests on their way: each fails at once, its '
        'body cancelled or its request aborted', () async {
      final body = _Endless('text/event-stream', utf8.encode(': ping\n\n'));
      final http = _Exchanges(
        (method, request) => switch (method) {
          'tools/call' => body.response(request),
          'resources/read' => null,
          _ => _accepted(request),
        },
      );
      final books = McpClient(
        'books',
        McpStreamableHttpClientTransport(url, http, modern: true),
        clientInfo: _info,
        protocol: McpClientProtocol.modern,
        requestTimeout: const Duration(seconds: 10),
      );
      final closed = throwsA(
        isA<McpError>().having((e) => e.message, 'message', contains('closed')),
      );
      final call = expectLater(books.callTool('find-book', const {}), closed);
      final read = expectLater(books.readResource('books://all'), closed);
      await body.listened.future.timeout(const Duration(seconds: 2));
      final watch = Stopwatch()..start();
      await books.close();
      await Future.wait([call, read]).timeout(const Duration(seconds: 1));
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
      await body.cancelled.future.timeout(const Duration(seconds: 1));
      await pumpEventQueue();
      expect(http.aborted, ['resources/read']);
    });
  });

  test('McpClients closes its clients together: a server that does not '
      'take the end of its session holds up no other', () async {
    final unreachable = Completer<void>();
    final transports = [
      _Recording(closeWaits: unreachable.future),
      _Recording(closeWaits: unreachable.future),
    ];
    final clients = McpClients([
      for (final (index, transport) in transports.indexed)
        McpClient('shelf-$index', transport, clientInfo: _info),
    ], initializeAtStart: false);
    final destroyed = clients.destroy();
    await pumpEventQueue();
    expect(
      [for (final transport in transports) transport.closing],
      [
        true,
        true,
      ],
    );
    unreachable.complete();
    await destroyed.timeout(const Duration(seconds: 1));
  });

  group('closing', () {
    test('close() from a loop over the notifications returns', () async {
      final transport = _Recording();
      final client = McpClient(
        'books',
        transport,
        clientInfo: _info,
        requestTimeout: const Duration(milliseconds: 500),
      );
      await client.initialize();
      final closed = Completer<void>();
      unawaited(() async {
        await for (final _ in client.notifications) {
          await client.close();
          closed.complete();
        }
      }());
      await Future<void>.delayed(Duration.zero);
      transport.onMessage!(
        const McpJsonRpcNotification('notifications/message', {
          'level': 'info',
          'data': 'the shelf is closing',
        }),
      );
      await closed.future.timeout(const Duration(seconds: 2));
    });

    test(
      'close() returns with a paused listener of the notifications',
      () async {
        final client = McpClient(
          'books',
          _Recording(),
          clientInfo: _info,
          requestTimeout: const Duration(milliseconds: 500),
        );
        await client.initialize();
        final subscription = client.notifications.listen((_) {})..pause();
        await client.close().timeout(const Duration(seconds: 2));
        await subscription.cancel();
      },
    );

    test('a client closed while its transport starts closes the transport '
        'again: no process is left running', () async {
      final started = Completer<void>();
      final transport = _SlowStart(started.future);
      final client = McpClient(
        'books',
        transport,
        clientInfo: _info,
        requestTimeout: const Duration(milliseconds: 500),
      );
      final initializing = client.initialize();
      await Future<void>.delayed(Duration.zero);
      await client.close();
      started.complete();
      await expectLater(initializing, throwsA(isA<McpError>()));
      expect(transport.closes, greaterThanOrEqualTo(2));
      expect(transport.requests, isEmpty);
    });
  });

  group('auto-configuration', () {
    test('a client per connection on the HttpTransport, its address '
        'allowed; the tools of the servers, not resolved by name', () async {
      final mapping = McpHttpServerTransport(_server());
      await const ApplicationContextRunner()
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
          .withAutoConfiguration(springBootStarterAiAutoConfiguration)
          .withAutoConfiguration(springBootStarterAiMcpClientAutoConfiguration)
          .withPropertyValues([
            'spring.ai.mcp.client.enabled=true',
            'spring.ai.mcp.client.name=shop',
            'spring.ai.mcp.client.streamable-http.connections.books.url=http://books.test',
          ])
          .withBean<HttpTransport>(() => _ServerBridge(mapping))
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final clients = context.getBean<McpClients>();
            expect(clients['books'].isInitialized, isTrue);
            expect(clients['books'].clientInfo.name, 'shop - books');
            expect(clients['books'].clientInfo.title, 'books');
            expect(
              (clients['books'].transport as McpStreamableHttpClientTransport)
                  .maxMessageSize,
              16 * 1024 * 1024,
            );
            final tools = context.getBean<McpToolCallbackProvider>();
            expect(tools.toolCallbacks, hasLength(2));
            final resolver = context.getBean<ToolCallbackResolver>();
            for (final tool in tools.toolCallbacks) {
              expect(resolver.resolve(tool.definition.name), isNull);
            }
            final addresses = [
              for (final contributor
                  in context.getBeanNamesForType<AllowedAddressesContributor>())
                contributor,
            ];
            expect(addresses, contains('mcpClientAddresses'));
          });
    });

    test('the build switch: spring.ai.mcp.client.enabled', () {
      expect(
        buildSwitch('springBootStarterAiMcpClientAutoConfiguration'),
        allOf(
          contains("'spring.ai.mcp.client.enabled'"),
          contains('whenMissing: BuildInclusion.never'),
        ),
      );
    });
  });
}

/// A transport whose server answers `initialize` and gives every list the
/// cursors of [cursorOf] (of the page number), one tool a page.
final class _Pages implements McpClientTransport {
  _Pages(this.cursorOf);

  final Object? Function(int page) cursorOf;
  int lists = 0;

  @override
  Future<void> start(
    void Function(McpJsonRpcMessage message) onMessage,
  ) async {}

  @override
  Future<McpJsonRpcMessage> request(
    McpJsonRpcRequest request, {
    Duration? timeout,
  }) async {
    if (request.method == 'initialize') {
      return McpJsonRpcResponse(request.id, {
        'protocolVersion': '2025-06-18',
        'capabilities': {'tools': <String, Object?>{}},
        'serverInfo': {'name': 'books', 'version': '1.0.0'},
      });
    }
    lists++;
    return McpJsonRpcResponse(request.id, {
      'tools': [
        {
          'name': 'shelf-$lists',
          'inputSchema': {'type': 'object'},
        },
      ],
      'nextCursor': ?cursorOf(lists),
    });
  }

  @override
  Future<void> send(McpJsonRpcMessage message, {Duration? timeout}) async {}

  @override
  Future<void> close({Duration? timeout}) async {}
}

/// An HttpTransport whose server answers each POST with [answer] (the
/// request's id given), as the content type says.
final class _Answers implements HttpTransport {
  _Answers(this.answer, {this.contentType = 'text/event-stream'});

  final Stream<List<int>> Function(Object? id) answer;
  final String contentType;

  @override
  Future<HttpResponse> send(HttpRequest request) async =>
      await (await stream(request)).read();

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) async {
    final id = (jsonDecode(utf8.decode(request.body!)) as Map)['id'];
    return StreamedHttpResponse(
      200,
      headers: HttpHeaders({'content-type': contentType}),
      body: answer(id),
      request: request,
    );
  }

  @override
  void close() {}
}

/// An HttpTransport whose server opens a session on `initialize` (JSON)
/// and answers every other request (a notification, a request, the
/// `DELETE`, the `GET` of a listen stream) with [status] and the body of
/// [body]; its `send` reads the whole body, as a transport does.
final class _Session implements HttpTransport {
  _Session(this.body, {this.status = 200});

  final Stream<List<int>> Function() body;
  final int status;
  final methods = <String>[];
  int deletes = 0;

  @override
  Future<HttpResponse> send(HttpRequest request) async =>
      await (await stream(request)).read();

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) async {
    if (request.method == HttpMethod.delete) {
      deletes++;
    } else if (request.body case final bytes?) {
      final message = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      methods.add('${message['method']}');
      if (message['method'] == 'initialize') {
        return StreamedHttpResponse(
          200,
          headers: HttpHeaders({
            'content-type': 'application/json',
            'mcp-session-id': 'shelf-1',
          }),
          body: Stream.value(
            utf8.encode(
              jsonEncode({
                'jsonrpc': '2.0',
                'id': message['id'],
                'result': {
                  'protocolVersion': '2025-06-18',
                  'capabilities': <String, Object?>{},
                  'serverInfo': {'name': 'books', 'version': '1.0.0'},
                },
              }),
            ),
          ),
          request: request,
        );
      }
    }
    return StreamedHttpResponse(
      status,
      headers: HttpHeaders({'content-type': 'application/json'}),
      body: body(),
      request: request,
    );
  }

  @override
  void close() {}
}

/// A body the server writes [chunk] of every few milliseconds, without
/// end: [written] counts them, [listened] completes when the client reads
/// it and [cancelled] when it cancels it.
final class _Endless {
  _Endless(this.contentType, this.chunk);

  final String contentType;
  final List<int> chunk;
  final listened = Completer<void>();
  final cancelled = Completer<void>();
  int written = 0;
  Timer? _timer;

  late final StreamController<List<int>> _body = StreamController(
    onListen: () {
      listened.complete();
      _timer = Timer.periodic(const Duration(milliseconds: 5), (_) {
        written++;
        _body.add(chunk);
      });
    },
    onCancel: () {
      _timer?.cancel();
      cancelled.complete();
    },
  );

  StreamedHttpResponse response(HttpRequest request) => StreamedHttpResponse(
    200,
    headers: HttpHeaders({'content-type': contentType}),
    body: _body.stream,
    request: request,
  );
}

/// An HttpTransport whose server opens a session on `initialize`, answers
/// `server/discover`, and hands every other exchange to [exchange] by its
/// method (`DELETE`, `GET`, or the JSON-RPC method): a response, or `null`
/// for one whose headers never come (the request waits for its abort;
/// [aborted] names those given up).
final class _Exchanges implements HttpTransport {
  _Exchanges(this.exchange);

  final StreamedHttpResponse? Function(String method, HttpRequest request)
  exchange;
  final methods = <String>[];
  final aborted = <String>[];

  @override
  Future<HttpResponse> send(HttpRequest request) async =>
      await (await stream(request)).read();

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) async {
    final message = switch (request.body) {
      final bytes? => jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
      null => null,
    };
    final method = message?['method'] as String? ?? request.method.value;
    methods.add(method);
    switch (method) {
      case 'initialize':
        return _json(request, {
          'protocolVersion': '2025-06-18',
          'capabilities': <String, Object?>{},
          'serverInfo': {'name': 'books', 'version': '1.0.0'},
        }, session: 'shelf-1');
      case 'server/discover':
        return _json(request, {
          'supportedVersions': ['2026-07-28'],
          'capabilities': <String, Object?>{},
        });
    }
    if (exchange(method, request) case final response?) {
      return response;
    }
    await (request.abort ?? Completer<void>().future);
    aborted.add(method);
    throw HttpTransportException('request aborted', request: request);
  }

  @override
  void close() {}
}

/// The JSON answer of [result] to [request] (a session's id with it).
StreamedHttpResponse _json(
  HttpRequest request,
  Map<String, Object?> result, {
  String? session,
}) => StreamedHttpResponse(
  200,
  headers: HttpHeaders({
    'content-type': 'application/json',
    'mcp-session-id': ?session,
  }),
  body: Stream.value(
    utf8.encode(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': (jsonDecode(utf8.decode(request.body!)) as Map)['id'],
        'result': result,
      }),
    ),
  ),
  request: request,
);

/// The `202` of a notification, or a `200` without a body.
StreamedHttpResponse _accepted(HttpRequest request) => StreamedHttpResponse(
  request.method == HttpMethod.post ? 202 : 200,
  body: const Stream.empty(),
  request: request,
);

/// A transport whose server answers `initialize` and every request with
/// an empty result; it names the requests and the messages sent, and
/// keeps the client's handler of messages. Its close waits for
/// [closeWaits] (when given).
final class _Recording implements McpClientTransport {
  _Recording({this.closeWaits});

  final Future<void>? closeWaits;
  void Function(McpJsonRpcMessage message)? onMessage;
  final requests = <String>[];
  final sent = <String>[];
  bool closing = false;

  @override
  Future<void> start(void Function(McpJsonRpcMessage message) onMessage) async {
    this.onMessage = onMessage;
  }

  @override
  Future<McpJsonRpcMessage> request(
    McpJsonRpcRequest request, {
    Duration? timeout,
  }) async {
    requests.add(request.method);
    return McpJsonRpcResponse(
      request.id,
      request.method == 'initialize'
          ? {
              'protocolVersion': '2025-06-18',
              'capabilities': {'tools': <String, Object?>{}},
              'serverInfo': {'name': 'books', 'version': '1.0.0'},
            }
          : const {},
    );
  }

  @override
  Future<void> send(McpJsonRpcMessage message, {Duration? timeout}) async {
    sent.add(switch (message) {
      McpJsonRpcNotification(:final method) => method,
      McpJsonRpcRequest(:final method) => method,
      _ => 'answer',
    });
  }

  @override
  Future<void> close({Duration? timeout}) async {
    closing = true;
    await closeWaits;
  }
}

Stream<List<int>> _events(List<Map<String, Object?>> messages) =>
    Stream.fromIterable([
      for (final message in messages)
        utf8.encode('event: message\ndata: ${jsonEncode(message)}\n\n'),
    ]);

final class _NoHttp implements HttpTransport {
  @override
  Future<HttpResponse> send(HttpRequest request) => throw UnimplementedError();

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) =>
      throw UnimplementedError();

  @override
  void close() {}
}

/// A transport whose start waits for [started]; it counts its closes and
/// names the requests it was asked.
final class _SlowStart implements McpClientTransport {
  _SlowStart(this.started);

  final Future<void> started;
  int closes = 0;
  final requests = <String>[];

  @override
  Future<void> start(void Function(McpJsonRpcMessage message) onMessage) =>
      started;

  @override
  Future<McpJsonRpcMessage> request(
    McpJsonRpcRequest request, {
    Duration? timeout,
  }) async {
    requests.add(request.method);
    return McpJsonRpcResponse(request.id, const {});
  }

  @override
  Future<void> send(McpJsonRpcMessage message, {Duration? timeout}) async {}

  @override
  Future<void> close({Duration? timeout}) async => closes++;
}
