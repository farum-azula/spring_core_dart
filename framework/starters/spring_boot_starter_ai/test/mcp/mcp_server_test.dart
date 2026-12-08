// The MCP server without a transport: the JSON-RPC messages read and
// written, a session of a revision with `initialize` (the version
// negotiated, a request before it refused, the log level, subscriptions),
// a request of 2026-07-28 (`server/discover`, the version checked, the
// result's type, server and cache hints), the tools, resources and their
// templates, prompts and completions, errors, pages, list changes.
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_features.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_execution_exception.dart';
import 'package:test/test.dart';

const _info = McpImplementation(name: 'books', version: '1.0.0');

McpServer _server({int? pageSize, bool resourceSubscribe = false}) => McpServer(
  _info,
  instructions: 'Ask about books.',
  pageSize: pageSize,
  resourceSubscribe: resourceSubscribe,
  listTtl: const Duration(minutes: 1),
  tools: [
    McpToolSpecification(
      const McpToolDefinition(
        name: 'find_book',
        description: 'Find a book by its ISBN',
        inputSchema: {
          'type': 'object',
          'properties': {
            'isbn': {'type': 'string'},
          },
          'required': ['isbn'],
        },
      ),
      (context, arguments) {
        context
          ..progress(1, total: 2, message: 'looking')
          ..log(McpLoggingLevel.info, 'found');
        return McpCallToolResult(
          [McpTextContent('Dune (${arguments['isbn']})')],
          structuredContent: {'title': 'Dune'},
        );
      },
    ),
    McpToolSpecification(
      const McpToolDefinition(name: 'fails', inputSchema: {'type': 'object'}),
      (context, arguments) => throw const FormatException('bad isbn'),
    ),
    McpToolSpecification(
      const McpToolDefinition(name: 'bug', inputSchema: {'type': 'object'}),
      (context, arguments) => throw StateError('secret internals'),
    ),
    McpToolSpecification(
      const McpToolDefinition(
        name: 'refuses',
        inputSchema: {'type': 'object'},
      ),
      (context, arguments) =>
          throw const McpError(McpError.invalidParams, 'No such shelf'),
    ),
  ],
  resources: [
    McpResourceSpecification(
      const McpResourceDefinition(
        uri: 'books://catalog',
        name: 'catalog',
        mimeType: 'application/json',
      ),
      (context, uri) => McpReadResourceResult([
        McpTextResourceContents(uri, '["Dune"]', mimeType: 'application/json'),
      ]),
    ),
  ],
  resourceTemplates: [
    McpResourceTemplateSpecification(
      const McpResourceTemplateDefinition(
        uriTemplate: 'books://{isbn}/chapters/{chapter}',
        name: 'chapter',
      ),
      (context, uri, variables) => McpReadResourceResult([
        McpTextResourceContents(
          uri,
          '${variables['isbn']}#${variables['chapter']}',
        ),
      ]),
    ),
  ],
  prompts: [
    McpPromptSpecification(
      const McpPromptDefinition(
        name: 'summarize',
        arguments: [McpPromptArgument(name: 'isbn', required: true)],
      ),
      (context, arguments) => McpGetPromptResult([
        McpPromptMessage.user('Summarize ${arguments['isbn']}.'),
      ], description: 'A summary'),
    ),
  ],
  completions: [
    McpCompletionSpecification(
      const McpCompletionReference.prompt('summarize'),
      (context, request) => McpCompleteResult([
        for (final isbn in ['9780441013593', '9780547928227'])
          if (isbn.startsWith(request.value)) isbn,
      ]),
    ),
  ],
);

McpJsonRpcRequest _request(
  String method, [
  Map<String, Object?>? params,
  Object id = 1,
]) => McpJsonRpcRequest(id, method, params);

Map<String, Object?> _modernMeta([String version = '2026-07-28']) => {
  McpServer.protocolVersionKey: version,
  McpServer.clientCapabilitiesKey: const <String, Object?>{},
  McpServer.clientInfoKey: {'name': 'claude', 'version': '9'},
};

Future<Map<String, Object?>> _result(
  McpServer server,
  McpJsonRpcRequest request, {
  McpServerSession? session,
  void Function(McpJsonRpcMessage)? notify,
}) async {
  final answer = await server.handle(request, session: session, notify: notify);
  expect(answer, isA<McpJsonRpcResponse>(), reason: '${answer?.toJson()}');
  return (answer! as McpJsonRpcResponse).result;
}

Future<McpError> _error(
  McpServer server,
  McpJsonRpcRequest request, {
  McpServerSession? session,
}) async {
  final answer = await server.handle(request, session: session);
  expect(answer, isA<McpJsonRpcErrorResponse>(), reason: '${answer?.toJson()}');
  return (answer! as McpJsonRpcErrorResponse).error;
}

Future<McpServerSession> _initialized(McpServer server) async {
  final session = McpServerSession('s1');
  await _result(
    server,
    _request('initialize', {
      'protocolVersion': '2025-11-25',
      'capabilities': {'sampling': <String, Object?>{}},
      'clientInfo': {'name': 'claude', 'version': '9'},
    }),
    session: session,
  );
  await server.handle(
    const McpJsonRpcNotification('notifications/initialized'),
    session: session,
  );
  return session;
}

void main() {
  group('JSON-RPC', () {
    test('a request, a notification, a result and an error are read and '
        'written back as they came', () {
      final messages = [
        {
          'jsonrpc': '2.0',
          'id': 7,
          'method': 'tools/list',
          'params': {'cursor': 'x'},
        },
        {'jsonrpc': '2.0', 'method': 'notifications/initialized'},
        {
          'jsonrpc': '2.0',
          'id': 'a',
          'result': {'tools': <Object?>[]},
        },
        {
          'jsonrpc': '2.0',
          'id': 7,
          'error': {'code': -32601, 'message': 'Method not found'},
        },
      ];
      final read = [for (final m in messages) McpJsonRpcMessage.fromJson(m)];
      expect(read.map((m) => m.runtimeType), [
        McpJsonRpcRequest,
        McpJsonRpcNotification,
        McpJsonRpcResponse,
        McpJsonRpcErrorResponse,
      ]);
      expect([for (final m in read) m.toJson()], messages);
    });

    test('what is not JSON-RPC 2.0 is an invalid request', () {
      for (final json in [
        <String, Object?>{'id': 1, 'method': 'x'},
        <String, Object?>{'jsonrpc': '2.0', 'id': 1.5, 'method': 'x'},
        <String, Object?>{
          'jsonrpc': '2.0',
          'id': 1,
          'method': 'x',
          'params': 3,
        },
        <String, Object?>{'jsonrpc': '2.0', 'id': 1},
        'text',
      ]) {
        expect(
          () => McpJsonRpcMessage.fromJson(json),
          throwsA(
            isA<McpError>().having(
              (e) => e.code,
              'code',
              McpError.invalidRequest,
            ),
          ),
          reason: '$json',
        );
      }
    });
  });

  group('a revision with initialize', () {
    test('initialize: the version asked when known, else the latest; the '
        "capabilities, the server and its instructions; the client's info "
        'kept in the session', () async {
      final server = _server();
      final session = McpServerSession('s1');
      final result = await _result(
        server,
        _request('initialize', {
          'protocolVersion': '2025-06-18',
          'capabilities': {'elicitation': <String, Object?>{}},
          'clientInfo': {'name': 'claude', 'version': '9'},
        }),
        session: session,
      );
      expect(result, {
        'protocolVersion': '2025-06-18',
        'capabilities': {
          'logging': <String, Object?>{},
          'completions': <String, Object?>{},
          'prompts': {'listChanged': true},
          'resources': {'listChanged': true},
          'tools': {'listChanged': true},
        },
        'serverInfo': {'name': 'books', 'version': '1.0.0'},
        'instructions': 'Ask about books.',
      });
      expect(session.protocolVersion, '2025-06-18');
      expect(session.clientInfo!.name, 'claude');
      expect(session.clientCapabilities.elicitation, isTrue);

      final other = await _result(
        server,
        _request('initialize', {'protocolVersion': '2099-01-01'}),
        session: McpServerSession('s2'),
      );
      expect(other['protocolVersion'], '2025-11-25');
    });

    test('a request before initialize is refused, a ping is not', () async {
      final server = _server();
      final session = McpServerSession('s1');
      expect(
        await _result(server, _request('ping'), session: session),
        <String, Object?>{},
      );
      final error = await _error(
        server,
        _request('tools/list'),
        session: session,
      );
      expect(error.code, McpError.invalidRequest);
    });

    test('tools: the list; a call with its arguments, progress and the log '
        'of the level set; failures', () async {
      final server = _server();
      final session = await _initialized(server);
      expect(session.initialized, isTrue);
      final list = await _result(
        server,
        _request('tools/list'),
        session: session,
      );
      expect(
        [for (final t in list['tools']! as List) (t as Map)['name']],
        [
          'find_book',
          'fails',
          'bug',
          'refuses',
        ],
      );
      expect((list['tools']! as List).first, {
        'name': 'find_book',
        'description': 'Find a book by its ISBN',
        'inputSchema': {
          'type': 'object',
          'properties': {
            'isbn': {'type': 'string'},
          },
          'required': ['isbn'],
        },
      });
      expect(list.containsKey('resultType'), isFalse);

      await _result(
        server,
        _request('logging/setLevel', {'level': 'info'}),
        session: session,
      );
      final sent = <McpJsonRpcMessage>[];
      final call = await _result(
        server,
        _request('tools/call', {
          'name': 'find_book',
          'arguments': {'isbn': '978'},
          '_meta': {'progressToken': 'p1'},
        }),
        session: session,
        notify: sent.add,
      );
      expect(call, {
        'content': [
          {'type': 'text', 'text': 'Dune (978)'},
        ],
        'structuredContent': {'title': 'Dune'},
      });
      expect(
        [for (final n in sent) n.toJson()],
        [
          {
            'jsonrpc': '2.0',
            'method': 'notifications/progress',
            'params': {
              'progressToken': 'p1',
              'progress': 1,
              'total': 2,
              'message': 'looking',
            },
          },
          {
            'jsonrpc': '2.0',
            'method': 'notifications/message',
            'params': {'level': 'info', 'data': 'found'},
          },
        ],
      );

      await _result(
        server,
        _request('logging/setLevel', {'level': 'error'}),
        session: session,
      );
      sent.clear();
      await _result(
        server,
        _request('tools/call', {
          'name': 'find_book',
          'arguments': {'isbn': '978'},
        }),
        session: session,
        notify: sent.add,
      );
      expect(sent, isEmpty);

      expect(
        await _result(
          server,
          _request('tools/call', {'name': 'fails'}),
          session: session,
        ),
        {
          'content': [
            {'type': 'text', 'text': 'bad isbn'},
          ],
          'isError': true,
        },
      );
      final bug = await _error(
        server,
        _request('tools/call', {'name': 'bug'}),
        session: session,
      );
      expect(bug.code, McpError.internalError);
      expect(bug.message, isNot(contains('secret')));
      final refused = await _error(
        server,
        _request('tools/call', {'name': 'refuses'}),
        session: session,
      );
      expect(refused.message, 'No such shelf');
      final unknown = await _error(
        server,
        _request('tools/call', {'name': 'nope'}),
        session: session,
      );
      expect(unknown.code, McpError.invalidParams);
      final method = await _error(
        server,
        _request('tasks/list'),
        session: session,
      );
      expect(method.code, McpError.methodNotFound);
    });

    test('resources: the list, the templates, a read of one and of a '
        'template with its variables decoded, an unknown one', () async {
      final server = _server();
      final session = await _initialized(server);
      expect(
        await _result(server, _request('resources/list'), session: session),
        {
          'resources': [
            {
              'uri': 'books://catalog',
              'name': 'catalog',
              'mimeType': 'application/json',
            },
          ],
        },
      );
      expect(
        await _result(
          server,
          _request('resources/templates/list'),
          session: session,
        ),
        {
          'resourceTemplates': [
            {
              'uriTemplate': 'books://{isbn}/chapters/{chapter}',
              'name': 'chapter',
            },
          ],
        },
      );
      expect(
        await _result(
          server,
          _request('resources/read', {'uri': 'books://catalog'}),
          session: session,
        ),
        {
          'contents': [
            {
              'uri': 'books://catalog',
              'mimeType': 'application/json',
              'text': '["Dune"]',
            },
          ],
        },
      );
      final chapter = await _result(
        server,
        _request('resources/read', {'uri': 'books://978%2D0/chapters/3'}),
        session: session,
      );
      expect(((chapter['contents']! as List).single as Map)['text'], '978-0#3');
      final unknown = await _error(
        server,
        _request('resources/read', {'uri': 'books://978/reviews'}),
        session: session,
      );
      expect(unknown.code, McpError.resourceNotFound);
      expect(unknown.data, {'uri': 'books://978/reviews'});
    });

    test('prompts and completions', () async {
      final server = _server();
      final session = await _initialized(server);
      expect(
        await _result(
          server,
          _request('prompts/get', {
            'name': 'summarize',
            'arguments': {'isbn': '978'},
          }),
          session: session,
        ),
        {
          'description': 'A summary',
          'messages': [
            {
              'role': 'user',
              'content': {'type': 'text', 'text': 'Summarize 978.'},
            },
          ],
        },
      );
      final missing = await _error(
        server,
        _request('prompts/get', {'name': 'summarize'}),
        session: session,
      );
      expect(missing.message, contains('isbn'));
      expect(
        await _result(
          server,
          _request('completion/complete', {
            'ref': {'type': 'ref/prompt', 'name': 'summarize'},
            'argument': {'name': 'isbn', 'value': '978054'},
          }),
          session: session,
        ),
        {
          'completion': {
            'values': ['9780547928227'],
          },
        },
      );
      expect(
        await _result(
          server,
          _request('completion/complete', {
            'ref': {'type': 'ref/resource', 'uri': 'books://{isbn}'},
            'argument': {'name': 'isbn', 'value': ''},
          }),
          session: session,
        ),
        {
          'completion': {'values': <String>[]},
        },
      );
      expect(
        const McpCompleteResult(['a', 'b']).toJson(),
        {
          'completion': {
            'values': ['a', 'b'],
          },
        },
      );
      expect(
        McpCompleteResult([for (var i = 0; i < 150; i++) '$i'])
                .toJson()['completion']!
            as Map,
        allOf(
          containsPair('total', 150),
          containsPair('hasMore', true),
          containsPair('values', hasLength(100)),
        ),
      );
    });

    test('pages of pageSize: the next cursor, the last page, an invalid '
        'cursor', () async {
      final server = _server(pageSize: 3);
      final session = await _initialized(server);
      final first = await _result(
        server,
        _request('tools/list'),
        session: session,
      );
      expect(first['tools'], hasLength(3));
      final second = await _result(
        server,
        _request('tools/list', {'cursor': first['nextCursor']}),
        session: session,
      );
      expect(second['tools'], hasLength(1));
      expect(second.containsKey('nextCursor'), isFalse);
      final invalid = await _error(
        server,
        _request('tools/list', {'cursor': '!!'}),
        session: session,
      );
      expect(invalid.code, McpError.invalidParams);
    });

    test(
      'a change of a list is notified; a resource update only to the '
      'sessions subscribed to it; subscribing needs the capability',
      () async {
        final server = _server(resourceSubscribe: true);
        final changes = <McpJsonRpcNotification>[];
        server.changes.listen(changes.add);
        server
          ..addTool(
            McpToolSpecification(
              const McpToolDefinition(
                name: 'new',
                inputSchema: {'type': 'object'},
              ),
              (context, arguments) => McpCallToolResult.text('ok'),
            ),
          )
          ..removeTool('new')
          ..removeTool('new')
          ..removePrompt('summarize');
        expect(
          [for (final c in changes) c.method],
          [
            McpServer.toolsListChanged,
            McpServer.toolsListChanged,
            McpServer.promptsListChanged,
          ],
        );

        final session = await _initialized(server);
        await _result(
          server,
          _request('resources/subscribe', {'uri': 'books://catalog'}),
          session: session,
        );
        server
          ..notifyResourceUpdated('books://catalog')
          ..notifyResourceUpdated('books://other');
        final updates = changes.where(
          (c) => c.method == McpServer.resourceUpdated,
        );
        expect([for (final u in updates) session.wants(u)], [true, false]);
        expect(
          session.wants(
            const McpJsonRpcNotification(McpServer.toolsListChanged),
          ),
          isTrue,
        );

        final plain = _server();
        final error = await _error(
          plain,
          _request('resources/subscribe', {'uri': 'books://catalog'}),
          session: await _initialized(plain),
        );
        expect(error.code, McpError.methodNotFound);
      },
    );
  });

  group('2026-07-28', () {
    test('server/discover: the versions, the capabilities, the instructions, '
        'the server in _meta, the cache hints', () async {
      final result = await _result(
        _server(),
        _request('server/discover', {'_meta': _modernMeta()}),
      );
      expect(result, {
        'supportedVersions': ['2026-07-28'],
        'capabilities': {
          'logging': <String, Object?>{},
          'completions': <String, Object?>{},
          'prompts': {'listChanged': true},
          'resources': {'listChanged': true},
          'tools': {'listChanged': true},
        },
        'instructions': 'Ask about books.',
        'resultType': 'complete',
        'ttlMs': 0,
        'cacheScope': 'private',
        '_meta': {
          McpServer.serverInfoKey: {'name': 'books', 'version': '1.0.0'},
        },
      });
    });

    test('a request names its version: an unsupported one is refused with '
        'the supported ones', () async {
      final error = await _error(
        _server(),
        _request('tools/list', {'_meta': _modernMeta('2026-01-01')}),
      );
      expect(error.code, McpError.unsupportedProtocolVersion);
      expect(error.data, {
        'supported': ['2026-07-28'],
        'requested': '2026-01-01',
      });
    });

    test('without a session: a list with the cache hints of listTtl, a call '
        'without them, the log level of _meta, an unknown resource an '
        'invalid param', () async {
      final server = _server();
      final list = await _result(
        server,
        _request('tools/list', {'_meta': _modernMeta()}),
      );
      expect(list['resultType'], 'complete');
      expect(list['ttlMs'], 60000);
      expect(list['cacheScope'], 'private');
      expect(list['tools'], hasLength(4));

      final sent = <McpJsonRpcMessage>[];
      final call = await _result(
        server,
        _request('tools/call', {
          'name': 'find_book',
          'arguments': {'isbn': '978'},
          '_meta': {..._modernMeta(), McpServer.logLevelKey: 'debug'},
        }),
        notify: sent.add,
      );
      expect(call['resultType'], 'complete');
      expect(call.containsKey('ttlMs'), isFalse);
      expect(
        (call['_meta']! as Map)[McpServer.serverInfoKey],
        {'name': 'books', 'version': '1.0.0'},
      );
      expect(
        [for (final n in sent) (n as McpJsonRpcNotification).method],
        ['notifications/message'],
      );

      final unknown = await _error(
        server,
        _request('resources/read', {
          'uri': 'books://nope',
          '_meta': _modernMeta(),
        }),
      );
      expect(unknown.code, McpError.invalidParams);
    });
  });

  test("a failed tool's exception reaches the client as the exception "
      "processor's message, never its text; a processor that throws gives "
      'a generic error', () async {
    McpServer server(ToolExecutionExceptionProcessor? processor) => McpServer(
      _info,
      toolExecutionExceptionProcessor:
          processor ?? const DefaultToolExecutionExceptionProcessor(),
      tools: [
        McpToolSpecification(
          const McpToolDefinition(
            name: 'shelve',
            inputSchema: {'type': 'object'},
          ),
          (context, arguments) => throw const _DatabaseException(
            'shelf full',
            'postgres://admin:hunter2@10.0.0.5/books',
          ),
        ),
      ],
    );
    final told = await _result(
      server(null),
      _request('tools/call', {'name': 'shelve'}),
    );
    expect(told['isError'], isTrue);
    expect(told['content'], [
      {'type': 'text', 'text': 'shelf full'},
    ]);
    final custom = await _result(
      server(_FixedMessage()),
      _request('tools/call', {'name': 'shelve'}),
    );
    expect(custom['content'], [
      {'type': 'text', 'text': 'The tool shelve failed'},
    ]);
    final thrown = await _error(
      server(const DefaultToolExecutionExceptionProcessor(alwaysThrow: true)),
      _request('tools/call', {'name': 'shelve'}),
    );
    expect(thrown.code, McpError.internalError);
    expect(thrown.message, isNot(contains('hunter2')));
    expect(thrown.message, isNot(contains('shelf')));
  });

  test('a URI template matches its URIs and gives their variables', () {
    final template = McpUriTemplate('books://{isbn}/chapters/{n}');
    expect(template.variables, ['isbn', 'n']);
    expect(template.match('books://978/chapters/2'), {'isbn': '978', 'n': '2'});
    expect(template.match('books://978/chapters/2/notes'), isNull);
    expect(template.match('books://978'), isNull);
    expect(McpUriTemplate('books://all').match('books://all'), isEmpty);
  });

  test('a variable never decodes to a path: no slash, backslash, . or ..; '
      'a broken escape is no match', () {
    final template = McpUriTemplate('file:///library/{name}');
    expect(template.match('file:///library/dune.md'), {'name': 'dune.md'});
    expect(template.match('file:///library/the%20dune'), {
      'name': 'the dune',
    });
    for (final uri in [
      'file:///library/..',
      'file:///library/.',
      'file:///library/%2e%2e',
      'file:///library/..%2F..%2Fetc%2Fpasswd',
      'file:///library/%2Fetc%2Fpasswd',
      'file:///library/..%5Csecrets',
      'file:///library/a/b',
      'file:///library/%zz',
      'file:///library/%ff',
    ]) {
      expect(template.match(uri), isNull, reason: uri);
    }
  });
}

/// An exception whose text holds what a client must not see.
final class _DatabaseException implements Exception {
  const _DatabaseException(this.message, this.url);

  final String message;
  final String url;

  @override
  String toString() => message;
}

final class _FixedMessage implements ToolExecutionExceptionProcessor {
  @override
  String process(ToolExecutionException exception) =>
      'The tool ${exception.definition.name} failed';
}
