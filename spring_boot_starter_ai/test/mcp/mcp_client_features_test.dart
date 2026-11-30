// What a server asks of its client and the client answers, on the wire:
// sampling, elicitation and roots over Streamable HTTP with a session and
// over stdio, refused without the capability or a session, bound by the
// server's request timeout; the client's consumers (log messages,
// progress, a changed list), its call timeout, its roots changes. The
// 2026-07-28 revision: the Mcp-Param headers of x-mcp-header arguments,
// the required client capabilities (-32021), the cache hints of a read
// and of discover, subscriptions off.
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../support/mcp_bridge.dart';

const _info = McpImplementation(name: 'shop', version: '1.0.0');
const _object = <String, Object?>{'type': 'object'};

// A tool that asks its client for a sample, an answer of the user and the
// roots, and says what it got.
McpToolSpecification _asking() => McpToolSpecification(
  const McpToolDefinition(name: 'ask', inputSchema: _object),
  (context, arguments) async {
    final sampled = await context.createMessage(
      McpCreateMessageRequest([
        McpSamplingMessage.text(McpRole.user, 'Summarize Dune'),
      ], maxTokens: 50),
    );
    final answer = await context.elicit(
      const McpElicitRequest(
        'Your name?',
        requestedSchema: {
          'type': 'object',
          'properties': {
            'name': {'type': 'string'},
          },
        },
      ),
    );
    final roots = await context.listRoots();
    await context.ping();
    return McpCallToolResult.text(
      '${(sampled.content.single as McpTextContent).text} by '
      '${sampled.model}; ${answer.action.name} ${answer.content?['name']}; '
      '${[for (final root in roots) root.uri].join(',')}',
    );
  },
);

McpServer _server({
  Duration requestTimeout = const Duration(seconds: 20),
  List<McpRootsChangeHandler> rootsChangeHandlers = const [],
  List<McpToolSpecification> tools = const [],
}) => McpServer(
  const McpImplementation(name: 'books', version: '2.0.0'),
  requestTimeout: requestTimeout,
  rootsChangeHandlers: rootsChangeHandlers,
  tools: [_asking(), ...tools],
);

McpClient _answering(McpClientTransport transport) => McpClient(
  'books',
  transport,
  clientInfo: _info,
  roots: [const McpRoot('file:///srv/books', name: 'books')],
  sampling: (request) => McpCreateMessageResult.text(
    'A desert planet (${request.maxTokens})',
    model: 'm1',
  ),
  elicitation: (request) =>
      const McpElicitResult(McpElicitAction.accept, content: {'name': 'Ana'}),
);

// The two ends of a stdio server, and its client's transport.
({McpStdioClientTransport transport, Future<void> serving}) _stdio(
  McpServer server,
) {
  final toServer = StreamController<List<int>>();
  final toClient = StreamController<List<int>>();
  final serving = McpStdioServerTransport(
    server,
    input: toServer.stream,
    output: toClient.sink,
  ).serve();
  return (
    transport: McpStdioClientTransport(
      'books-server',
      start: (command, arguments, environment) async => (
        stdin: toServer.sink,
        stdout: toClient.stream,
        stderr: const Stream<List<int>>.empty(),
        kill: () {},
      ),
    ),
    serving: serving.whenComplete(toClient.close),
  );
}

String _text(McpCallToolResult result) =>
    (result.content.single as McpTextContent).text;

Map<String, Object?> _body(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

void main() {
  group('the server asks its client', () {
    test(
      'Streamable HTTP: the requests on the call stream, the answers '
      'posted in the session; the capabilities the client declared',
      () async {
        final mapping = McpHttpServerTransport(_server());
        final http = McpServerBridge(mapping);
        final client = _answering(
          McpStreamableHttpClientTransport(Uri.parse('http://books/mcp'), http),
        );
        await client.initialize();
        expect(
          _body(http.requests.first)['params'],
          containsPair(
            'capabilities',
            {
              'roots': {'listChanged': true},
              'sampling': <String, Object?>{},
              'elicitation': <String, Object?>{},
            },
          ),
        );
        final result = await client.callTool('ask', {});
        expect(
          _text(result),
          'A desert planet (50) by m1; accept Ana; file:///srv/books',
        );
        final answers = [
          for (final request in http.requests)
            if (request.body != null && _body(request)['result'] != null)
              _body(request),
        ];
        expect(
          [for (final a in answers) a['id']],
          [
            'server-1',
            'server-2',
            'server-3',
            'server-4',
          ],
        );
        expect(
          {for (final r in http.requests) r.headers['mcp-session-id']}.length,
          2,
          reason: 'initialize has none, every other request the session',
        );
        await client.close();
      },
    );

    test('stdio: the same, and a change of the roots told to the '
        'server, whose handlers get them', () async {
      final changed = Completer<List<String>>();
      final (:transport, :serving) = _stdio(
        _server(
          rootsChangeHandlers: [
            (context, roots) => changed.complete([
              for (final root in roots) '${root.name}=${root.uri}',
            ]),
          ],
        ),
      );
      final client = _answering(transport);
      expect(
        _text(await client.callTool('ask', {})),
        'A desert planet (50) by m1; accept Ana; file:///srv/books',
      );
      await client.addRoot(const McpRoot('file:///srv/maps', name: 'maps'));
      expect(await changed.future, [
        'books=file:///srv/books',
        'maps=file:///srv/maps',
      ]);
      expect(client.roots, hasLength(2));
      await client.close();
      await serving;
    });

    test('refused: a client without the capability, a request without a '
        'session (stateless), an answer later than request-timeout', () async {
      final plain = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://books/mcp'),
          McpServerBridge(McpHttpServerTransport(_server())),
        ),
        clientInfo: _info,
      );
      await expectLater(
        plain.callTool('ask', {}),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            'Client must be configured with sampling capabilities',
          ),
        ),
      );
      final stateless = _answering(
        McpStreamableHttpClientTransport(
          Uri.parse('http://books/mcp'),
          McpServerBridge(
            McpHttpServerTransport(
              _server(),
              protocol: McpHttpProtocol.stateless,
            ),
          ),
        ),
      );
      await expectLater(
        stateless.callTool('ask', {}),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('no session to answer in'),
          ),
        ),
      );

      final never = Completer<McpCreateMessageResult>();
      final (:transport, :serving) = _stdio(
        _server(requestTimeout: const Duration(milliseconds: 50)),
      );
      final slow = McpClient(
        'books',
        transport,
        clientInfo: _info,
        sampling: (request) => never.future,
      );
      await expectLater(
        slow.callTool('ask', {}),
        throwsA(
          isA<McpError>().having(
            (e) => e.message,
            'message',
            contains('did not answer sampling/createMessage'),
          ),
        ),
      );
      await slow.close();
      await serving;
    });
  });

  group("the client's consumers", () {
    test('log messages of the level asked for, the progress of every '
        'call, the tools listed again when they change', () async {
      final server = McpServer(
        const McpImplementation(name: 'books', version: '2.0.0'),
        tools: [
          McpToolSpecification(
            const McpToolDefinition(name: 'find', inputSchema: _object),
            (context, arguments) {
              context
                ..log(McpLoggingLevel.debug, 'too fine')
                ..log(McpLoggingLevel.warning, {'shelf': 'empty'}, logger: 'db')
                ..progress(1, total: 2, message: 'looking');
              return McpCallToolResult.text('ok');
            },
          ),
        ],
      );
      final messages = <McpLoggingMessage>[];
      final progress = <McpProgressNotification>[];
      final tools = Completer<List<McpToolDefinition>>();
      final client = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://books/mcp'),
          McpServerBridge(McpHttpServerTransport(server)),
          listen: true,
        ),
        clientInfo: _info,
        loggingConsumers: [messages.add],
        progressConsumers: [progress.add],
        toolsChangeConsumers: [tools.complete],
      );
      await client.setLoggingLevel(McpLoggingLevel.info);
      expect(client.loggingLevel, McpLoggingLevel.info);
      await client.callTool('find', {});
      expect(
        [for (final m in messages) m.toJson()],
        [
          {
            'level': 'warning',
            'logger': 'db',
            'data': {'shelf': 'empty'},
          },
        ],
      );
      expect(progress.single.progress, 1);
      expect(progress.single.message, 'looking');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      server.addTool(
        McpToolSpecification(
          const McpToolDefinition(name: 'shelf', inputSchema: _object),
          (context, arguments) => McpCallToolResult.text('shelf'),
        ),
      );
      expect([for (final t in await tools.future) t.name], ['find', 'shelf']);
      await client.close();
    });

    test('a call longer than callTimeout fails naming the server and the '
        'tool; the requests before it do not count', () async {
      final never = Completer<McpCallToolResult>();
      final client = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://books/mcp'),
          McpServerBridge(
            McpHttpServerTransport(
              McpServer(
                const McpImplementation(name: 'books', version: '1'),
                tools: [
                  McpToolSpecification(
                    const McpToolDefinition(name: 'hang', inputSchema: _object),
                    (context, arguments) => never.future,
                  ),
                ],
              ),
            ),
          ),
        ),
        clientInfo: _info,
        callTimeout: const Duration(milliseconds: 50),
      );
      expect(await client.listTools(), hasLength(1));
      await expectLater(
        client.callTool('hang', {}),
        throwsA(
          isA<TimeoutException>().having(
            (e) => e.message,
            'message',
            "The MCP server 'books' did not finish the tool call hang "
                '(call-timeout)',
          ),
        ),
      );
    });
  });

  group('2026-07-28', () {
    McpServer regional() => McpServer(
      const McpImplementation(name: 'books', version: '2.0.0'),
      tools: [
        McpToolSpecification(
          const McpToolDefinition(
            name: 'find_in',
            inputSchema: {
              'type': 'object',
              'properties': {
                'region': {'type': 'string', 'x-mcp-header': 'region'},
                'copies': {'type': 'integer', 'x-mcp-header': 'copies'},
                'isbn': {'type': 'string'},
              },
            },
          ),
          (context, arguments) => McpCallToolResult.text(
            '${arguments['isbn']} in ${arguments['region']}',
          ),
        ),
      ],
    );

    test('a tool call repeats the x-mcp-header arguments in Mcp-Param '
        'headers (base64 for what HTTP cannot carry); a missing or another '
        'header is -32020', () async {
      final mapping = McpHttpServerTransport(
        regional(),
        protocol: McpHttpProtocol.modern,
      );
      final http = McpServerBridge(mapping);
      final client = McpClient(
        'books',
        McpStreamableHttpClientTransport(
          Uri.parse('http://books/mcp'),
          http,
          modern: true,
        ),
        clientInfo: _info,
        protocol: McpClientProtocol.modern,
      );
      await client.listTools();
      final result = await client.callTool('find_in', {
        'region': 'Zürich',
        'copies': 2,
        'isbn': '978',
      });
      expect(_text(result), '978 in Zürich');
      final call = http.requests.last;
      expect(
        call.headers['mcp-param-region'],
        '=?base64?${base64.encode(utf8.encode('Zürich'))}?=',
      );
      expect(call.headers['mcp-param-copies'], '2');
      expect(call.headers['mcp-param-isbn'], isNull);

      Future<(int, Map<String, Object?>)> post(Map<String, String> headers) {
        final request =
            MockServerHttpRequest(
              HttpMethod.post,
              'http://books/mcp',
              headers: HttpHeaders({
                'content-type': 'application/json',
                'mcp-method': 'tools/call',
                'mcp-name': 'find_in',
                ...headers,
              }),
            )..setBody(
              utf8.encode(
                jsonEncode({
                  'jsonrpc': '2.0',
                  'id': 7,
                  'method': 'tools/call',
                  'params': {
                    'name': 'find_in',
                    'arguments': {'region': 'Bern', 'isbn': '1'},
                    '_meta': {
                      McpServer.protocolVersionKey: '2026-07-28',
                      McpServer.clientCapabilitiesKey: <String, Object?>{},
                    },
                  },
                }),
              ),
            );
        final response = MockServerHttpResponse();
        return mapping
            .getHandler(request)!
            .handle(request, response)
            .then(
              (_) => (
                response.statusCode,
                jsonDecode(response.bodyText) as Map<String, Object?>,
              ),
            );
      }

      final (missing, missingBody) = await post({});
      expect(missing, 400);
      expect((missingBody['error']! as Map)['code'], McpError.headerMismatch);
      final (other, _) = await post({'mcp-param-region': 'Basel'});
      expect(other, 400);
      final (right, rightBody) = await post({'mcp-param-region': 'Bern'});
      expect(right, 200);
      expect(rightBody['result'], isNotNull);
    });

    test('header values: ASCII as it is, any other text in base64; a '
        'broken base64 is no value', () {
      expect(McpHeaderValues.encode('find_book'), 'find_book');
      expect(McpHeaderValues.encode(3), '3');
      expect(McpHeaderValues.encode(3.0), '3');
      expect(McpHeaderValues.encode(true), 'true');
      expect(McpHeaderValues.encode(' padded'), startsWith('=?base64?'));
      expect(McpHeaderValues.decode(McpHeaderValues.encode('日本')), '日本');
      expect(McpHeaderValues.decode('=?base64?***?='), isNull);
    });

    Map<String, Object?> meta(Map<String, Object?> capabilities) => {
      McpServer.protocolVersionKey: '2026-07-28',
      McpServer.clientCapabilitiesKey: capabilities,
    };

    test('a feature that needs a client capability: -32021 with the '
        'missing ones, unless the client declares them; the revisions '
        'before 2026-07-28 do not check', () async {
      final server = McpServer(
        const McpImplementation(name: 'books', version: '2.0.0'),
        tools: [
          McpToolSpecification(
            const McpToolDefinition(name: 'draft', inputSchema: _object),
            (context, arguments) => McpCallToolResult.text('drafted'),
            requiredCapabilities: const [
              McpClientCapability.sampling,
              McpClientCapability.elicitationUrl,
            ],
          ),
        ],
        prompts: [
          McpPromptSpecification(
            const McpPromptDefinition(name: 'roots'),
            (context, arguments) => const McpGetPromptResult([]),
            requiredCapabilities: const [McpClientCapability.roots],
          ),
        ],
      );
      final refused = await server.handle(
        McpJsonRpcRequest(1, 'tools/call', {
          'name': 'draft',
          '_meta': meta({
            'elicitation': <String, Object?>{},
          }),
        }),
      );
      expect((refused! as McpJsonRpcErrorResponse).error.toJson(), {
        'code': -32021,
        'message': 'Missing required client capability',
        'data': {
          'requiredCapabilities': {
            'elicitation': {'url': <String, Object?>{}},
            'sampling': <String, Object?>{},
          },
        },
      });
      final served = await server.handle(
        McpJsonRpcRequest(2, 'tools/call', {
          'name': 'draft',
          '_meta': meta({
            'sampling': <String, Object?>{},
            'elicitation': {'url': <String, Object?>{}},
          }),
        }),
      );
      expect(served, isA<McpJsonRpcResponse>());
      final prompt = await server.handle(
        McpJsonRpcRequest(3, 'prompts/get', {
          'name': 'roots',
          '_meta': meta(const {}),
        }),
      );
      expect(
        (prompt! as McpJsonRpcErrorResponse).error.code,
        McpError.missingRequiredClientCapability,
      );
      final session = McpServerSession('s');
      await server.handle(
        const McpJsonRpcRequest(4, 'initialize', {
          'protocolVersion': '2025-11-25',
        }),
        session: session,
      );
      final legacy = await server.handle(
        const McpJsonRpcRequest(5, 'tools/call', {'name': 'draft'}),
        session: session,
      );
      expect(legacy, isA<McpJsonRpcResponse>());
    });

    test("a read's cache hints are its resource's (none before "
        "2026-07-28); discover's its own scope; lists keep theirs", () async {
      final server = McpServer(
        const McpImplementation(name: 'books', version: '2.0.0'),
        discoverTtl: const Duration(hours: 1),
        discoverCacheScope: McpCacheScope.public,
        listTtl: const Duration(minutes: 1),
        resources: [
          McpResourceSpecification(
            const McpResourceDefinition(uri: 'books://all', name: 'all'),
            (context, uri) =>
                McpReadResourceResult([McpTextResourceContents(uri, 'Dune')]),
            ttl: const Duration(seconds: 30),
            cacheScope: McpCacheScope.public,
          ),
        ],
      );
      Future<Map<String, Object?>> result(String method, [Object? uri]) async =>
          ((await server.handle(
                    McpJsonRpcRequest(1, method, {
                      'uri': ?uri,
                      '_meta': meta(const {}),
                    }),
                  ))!
                  as McpJsonRpcResponse)
              .result;
      final read = await result('resources/read', 'books://all');
      expect([read['ttlMs'], read['cacheScope']], [30000, 'public']);
      final discover = await result('server/discover');
      expect([discover['ttlMs'], discover['cacheScope']], [3600000, 'public']);
      final list = await result('resources/list');
      expect([list['ttlMs'], list['cacheScope']], [60000, 'private']);
      final session = McpServerSession('s');
      await server.handle(
        const McpJsonRpcRequest(2, 'initialize', {}),
        session: session,
      );
      final legacy = await server.handle(
        const McpJsonRpcRequest(3, 'resources/read', {'uri': 'books://all'}),
        session: session,
      );
      expect(
        (legacy! as McpJsonRpcResponse).result.containsKey('ttlMs'),
        isFalse,
      );
    });

    test('subscriptions off: subscriptions/listen is not a method', () async {
      final mapping = McpHttpServerTransport(
        regional(),
        protocol: McpHttpProtocol.modern,
        subscriptions: false,
      );
      final request =
          MockServerHttpRequest(
            HttpMethod.post,
            'http://books/mcp',
            headers: HttpHeaders({
              'content-type': 'application/json',
              'accept': 'application/json, text/event-stream',
              'mcp-method': 'subscriptions/listen',
            }),
          )..setBody(
            utf8.encode(
              jsonEncode({
                'jsonrpc': '2.0',
                'id': 1,
                'method': 'subscriptions/listen',
                'params': {
                  '_meta': meta(const {}),
                  'notifications': <String, Object?>{},
                },
              }),
            ),
          );
      final response = MockServerHttpResponse();
      await mapping.getHandler(request)!.handle(request, response);
      expect(
        ((jsonDecode(response.bodyText) as Map)['error'] as Map)['code'],
        McpError.methodNotFound,
      );
    });
  });
}
