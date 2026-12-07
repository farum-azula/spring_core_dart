// The servers' tools as tools of the chat models: what of a call's tool
// context goes to the server as _meta (Spring AI's default converter,
// none, the application's own; the 2026-07-28 keys the client sets
// itself kept), the 2026-07-28 connections named <connection>_<tool>
// (a long name ending in its hash), filtered by their own filter, a
// structured result returned with its content; two tools of one name. A
// server's malformed answer reaches the model as the tool's failure, and
// the schema's reads fail with an McpError, never a TypeError. A legacy
// result with no content but structured content gives it as text.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

import '../support/mcp_bridge.dart';

const _info = McpImplementation(name: 'shop', version: '1.0.0');

// A server whose tool `whoami` answers with the _meta it got, and whose
// tool `shelf` has a structured result.
McpServer _server() => McpServer(
  const McpImplementation(name: 'books', version: '2.0.0'),
  tools: [
    McpToolSpecification(
      const McpToolDefinition(
        name: 'whoami',
        description: 'Who asks',
        inputSchema: {'type': 'object'},
      ),
      (context, arguments) => McpCallToolResult.text(
        jsonEncode({
          for (final MapEntry(:key, :value) in context.meta.entries)
            if (key != 'progressToken') key: value,
        }),
      ),
    ),
    McpToolSpecification(
      const McpToolDefinition(
        name: 'shelf',
        inputSchema: {'type': 'object'},
      ),
      (context, arguments) => const McpCallToolResult(
        [McpTextContent('Dune')],
        structuredContent: {'books': 1},
      ),
    ),
  ],
);

McpClient _client(
  String name, {
  McpClientProtocol protocol = McpClientProtocol.legacy,
}) {
  final modern = protocol == McpClientProtocol.modern;
  return McpClient(
    name,
    McpStreamableHttpClientTransport(
      Uri.parse('http://$name/mcp'),
      McpServerBridge(
        McpHttpServerTransport(
          _server(),
          protocol: modern
              ? McpHttpProtocol.modern
              : McpHttpProtocol.streamable,
        ),
      ),
      modern: modern,
    ),
    clientInfo: _info,
    protocol: protocol,
  );
}

Future<Map<String, Object?>> _metaOf(
  ToolCallback callback,
  ToolContext context,
) async {
  final content = jsonDecode(await callback.call('{}', context)) as List;
  return jsonDecode((content.single as Map)['text'] as String)
      as Map<String, Object?>;
}

void main() {
  const tool = McpToolDefinition(
    name: 'whoami',
    inputSchema: {'type': 'object'},
  );
  const context = ToolContext({
    'tenant': 'acme',
    'nothing': null,
    McpToolUtils.exchangeKey: 'the server request',
  });

  group('the tool context as _meta', () {
    test(
      "nothing by default; Spring AI's defaultConverter: every value but "
      "nulls and the server's own request",
      () async {
        final callback = McpToolCallback(_client('books'), tool);
        expect(await _metaOf(callback, context), isEmpty);
        expect(
          await _metaOf(
            McpToolCallback(
              _client('books'),
              tool,
              metaConverter: ToolContextToMcpMetaConverter.defaultConverter,
            ),
            context,
          ),
          {'tenant': 'acme'},
        );
        expect(
          ToolContextToMcpMetaConverter.defaultConverter.convert(context),
          {'tenant': 'acme'},
        );
      },
    );

    test('none (noOp), or what the application says', () async {
      final client = _client('books');
      expect(
        await _metaOf(
          // noOp is the default.
          McpToolCallback(client, tool),
          context,
        ),
        isEmpty,
      );
      expect(
        await _metaOf(
          McpToolCallback(
            client,
            tool,
            metaConverter: ToolContextToMcpMetaConverter.of(
              (context) => {'org': context.values['tenant']},
            ),
          ),
          context,
        ),
        {'org': 'acme'},
      );
    });

    test('2026-07-28: the keys the client sets itself are not taken from '
        'the context', () async {
      final client = _client('books', protocol: McpClientProtocol.modern);
      final meta = await _metaOf(
        McpModernToolCallback(
          client,
          tool,
          metaConverter: ToolContextToMcpMetaConverter.defaultConverter,
        ),
        const ToolContext({
          'tenant': 'acme',
          'progressToken': 'forged',
          'io.modelcontextprotocol/clientInfo': 'forged',
        }),
      );
      expect(meta['tenant'], 'acme');
      expect(meta['io.modelcontextprotocol/clientInfo'], {
        'name': 'shop',
        'version': '1.0.0',
      });
    });
  });

  group('the tools of 2026-07-28 connections', () {
    test('named <connection>_<tool>, the content and the structured '
        'result back, filtered by a McpModernToolFilter', () async {
      final provider = McpModernToolCallbackProvider([
        McpModernConnection.shared(
          _client('my-books', protocol: McpClientProtocol.modern),
        ),
      ]);
      await provider.afterPropertiesSet();
      final tools = await provider.resolveToolCallbacks();
      expect(
        [for (final t in tools) t.definition.name],
        ['my_books_whoami', 'my_books_shelf'],
      );
      final shelf = tools.last;
      expect(shelf, isA<McpModernToolCallback>());
      expect(jsonDecode(await shelf.call('{}')), {
        'content': [
          {'type': 'text', 'text': 'Dune'},
        ],
        'structuredContent': {'books': 1},
      });

      final filtered = McpModernToolCallbackProvider(
        [
          McpModernConnection.shared(
            _client('books', protocol: McpClientProtocol.modern),
          ),
        ],
        filter: McpModernToolFilter.of(
          (connection, tool) =>
              connection.name == 'books' && tool.name == 'shelf',
        ),
      );
      await filtered.afterPropertiesSet();
      expect(
        [
          for (final t in await filtered.resolveToolCallbacks())
            t.definition.name,
        ],
        ['books_shelf'],
      );
    });

    test("connectionPrefix: a long name keeps its start and ends in Java's "
        'hashCode of both names; noPrefix keeps the tool name', () {
      const connection = McpModernConnectionInfo(
        'library_of_the_northern_quarter_of_the_old_town',
        _info,
      );
      const long = McpToolDefinition(
        name: 'find_every_book_by_its_author_and_its_year',
        inputSchema: {},
      );
      final name = McpModernToolNamePrefixGenerator.connectionPrefix
          .prefixedToolName(connection, long);
      expect(
        name,
        'library_of_the_northern_quarter_of_the_old_town_find_ev_37307a8b',
      );
      expect(
        name,
        hasLength(McpModernToolNamePrefixGenerator.maxToolNameLength),
      );
      expect(
        McpModernToolNamePrefixGenerator.connectionPrefix.prefixedToolName(
          const McpModernConnectionInfo('a', _info),
          const McpToolDefinition(name: 'find.book', inputSchema: {}),
        ),
        'a_findbook',
      );
      expect(
        McpModernToolNamePrefixGenerator.noPrefix.prefixedToolName(
          connection,
          long,
        ),
        long.name,
      );
    });

    test('two tools of one name (noPrefix over two connections) are a '
        'StateError, as are those of a legacy and a modern tool', () async {
      final provider = McpModernToolCallbackProvider(
        [
          McpModernConnection.shared(
            _client('a', protocol: McpClientProtocol.modern),
          ),
          McpModernConnection.shared(
            _client('b', protocol: McpClientProtocol.modern),
          ),
        ],
        names: McpModernToolNamePrefixGenerator.noPrefix,
      );
      await provider.afterPropertiesSet();
      await expectLater(
        provider.resolveToolCallbacks(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'Multiple tools with the same name (whoami, shelf)',
          ),
        ),
      );

      final both = McpToolCallbackProvider(
        [_client('books')],
        modern: McpModernToolCallbackProvider(
          [
            McpModernConnection.shared(
              _client('c', protocol: McpClientProtocol.modern),
            ),
          ],
          names: McpModernToolNamePrefixGenerator.noPrefix,
        ),
      );
      await both.afterPropertiesSet();
      await expectLater(both.resolveToolCallbacks(), throwsStateError);
      await both.destroy();
    });
  });

  group('what a server answers', () {
    Future<ToolResultPart> toolResult(Map<String, Object?> result) async {
      final client = McpClient(
        'books',
        _Answers({
          'tools/list': {
            'tools': [
              {
                'name': 'find',
                'inputSchema': {'type': 'object'},
              },
            ],
          },
          'tools/call': result,
        }),
        clientInfo: _info,
      );
      final provider = McpToolCallbackProvider([client]);
      await provider.afterPropertiesSet();
      final model = MockChatModel()
        ..respondToolCalls([
          const ToolCallPart(id: 'c1', name: 'find', arguments: '{}'),
        ])
        ..respond('done');
      final answer = await ChatClient.create(
        model,
      ).prompt('Find Dune').tools(provider.toolCallbacks).call().content();
      expect(answer, 'done');
      await provider.destroy();
      return (model.lastPrompt.messages.last as ToolResponseMessage)
          .responses
          .single;
    }

    test('a malformed tools/call result reaches the model as the '
        "tool's failure; the chat call goes on", () async {
      expect(
        (await toolResult({'content': 'not a list'})).result,
        contains('content'),
      );
      expect(
        (await toolResult({
          'content': [5],
        })).result,
        contains('content'),
      );
    });

    test('a result marked as an error reaches the model as '
        '"Error calling tool"', () async {
      expect(
        (await toolResult({
          'content': [
            {'type': 'text', 'text': 'no such shelf'},
          ],
          'isError': true,
        })).result,
        allOf(startsWith('Error calling tool: '), contains('no such shelf')),
      );
    });

    test('a result with no content but structured content reaches the '
        'model as that structured content, as text; with content, as its '
        'content', () async {
      const book = {'title': 'Dune', 'shelf': 4};
      final text = [
        {'type': 'text', 'text': jsonEncode(book)},
      ];
      expect(
        jsonDecode(
          (await toolResult({
            'content': <Object?>[],
            'structuredContent': book,
          })).result,
        ),
        text,
      );
      expect(
        (await toolResult({
          'content': <Object?>[],
          'structuredContent': book,
          'isError': true,
        })).result,
        'Error calling tool: ${jsonEncode(text)}',
      );
      expect(
        jsonDecode(
          (await toolResult({
            'content': [
              {'type': 'text', 'text': 'Dune, shelf 4'},
            ],
            'structuredContent': book,
          })).result,
        ),
        [
          {'type': 'text', 'text': 'Dune, shelf 4'},
        ],
      );
    });

    test('the lists, the handshake and the schema fail with an McpError on '
        'a field of the wrong type', () async {
      Matcher mcpError(String field) => throwsA(
        isA<McpError>().having((e) => e.message, 'message', contains(field)),
      );
      for (final tools in [
        'many',
        [5],
      ]) {
        await expectLater(
          McpClient(
            'books',
            _Answers({
              'tools/list': {'tools': tools},
            }),
            clientInfo: _info,
          ).listTools(),
          mcpError('tools'),
        );
      }
      for (final (initialize, field) in [
        ({'capabilities': 'all'}, 'capabilities'),
        ({'instructions': 5}, 'instructions'),
        ({'serverInfo': 'books'}, 'serverInfo'),
      ]) {
        await expectLater(
          McpClient(
            'books',
            _Answers({'initialize': initialize}),
            clientInfo: _info,
          ).initialize(),
          mcpError(field),
        );
      }
      for (final (discover, field) in [
        ({'supportedVersions': '2026-07-28'}, 'supportedVersions'),
        (
          {
            'supportedVersions': ['2026-07-28'],
            '_meta': 'books',
          },
          '_meta',
        ),
      ]) {
        await expectLater(
          McpClient(
            'books',
            _Answers({'server/discover': discover}),
            clientInfo: _info,
            protocol: McpClientProtocol.modern,
          ).initialize(),
          mcpError(field),
        );
      }
      expect(
        () => McpToolDefinition.fromJson(const {
          'name': 'find',
          'title': 5,
        }),
        mcpError('title'),
      );
      expect(
        () => McpGetPromptResult.fromJson(const {
          'messages': [1],
        }),
        mcpError('messages'),
      );
      expect(
        () => McpCreateMessageRequest.fromJson(const {
          'stopSequences': [1],
        }),
        mcpError('stopSequences'),
      );
      expect(
        () => McpResourceDefinition.fromJson(const {
          'uri': 'books://1',
          'name': 'Dune',
          'size': 'big',
        }),
        mcpError('size'),
      );
    });

    test('a modern tools/list of the wrong type does not fail the transport '
        'that reads its headers', () async {
      final transport = McpStreamableHttpClientTransport(
        Uri.parse('http://books.test/mcp'),
        _ToolsListOverHttp(),
        modern: true,
      );
      final answer = await transport.request(
        const McpJsonRpcRequest(1, 'tools/list'),
      );
      expect(answer, isA<McpJsonRpcResponse>());
    });
  });
}

/// A transport whose server answers each method with the result of
/// [results] (`initialize` and `server/discover` completed with what a
/// server says when [results] does not name them).
final class _Answers implements McpClientTransport {
  _Answers(this.results);

  final Map<String, Map<String, Object?>> results;

  @override
  Future<void> start(
    void Function(McpJsonRpcMessage message) onMessage,
  ) async {}

  @override
  Future<McpJsonRpcMessage> request(
    McpJsonRpcRequest request, {
    Duration? timeout,
  }) async => McpJsonRpcResponse(request.id, {
    ...switch (request.method) {
      'initialize' => {
        'protocolVersion': '2025-06-18',
        'capabilities': {'tools': <String, Object?>{}},
        'serverInfo': {'name': 'books', 'version': '1.0.0'},
      },
      'server/discover' => {
        'supportedVersions': ['2026-07-28'],
      },
      _ => const <String, Object?>{},
    },
    ...?results[request.method],
  });

  @override
  Future<void> send(McpJsonRpcMessage message, {Duration? timeout}) async {}

  @override
  Future<void> close({Duration? timeout}) async {}
}

/// An HttpTransport whose server answers a tools/list with tools that are
/// no list.
final class _ToolsListOverHttp implements HttpTransport {
  @override
  Future<HttpResponse> send(HttpRequest request) async =>
      await (await stream(request)).read();

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) async {
    final id = (jsonDecode(utf8.decode(request.body!)) as Map)['id'];
    return StreamedHttpResponse(
      200,
      headers: HttpHeaders({'content-type': 'application/json'}),
      body: Stream.value(
        utf8.encode(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': id,
            'result': {'tools': 'many'},
          }),
        ),
      ),
      request: request,
    );
  }

  @override
  void close() {}
}
