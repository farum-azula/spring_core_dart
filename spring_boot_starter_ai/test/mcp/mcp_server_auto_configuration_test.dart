// The MCP server of spring.ai.mcp.server.*: the server bean with its name
// and capabilities, a bean's @McpTool, @McpResource, @McpPrompt and
// @McpComplete methods as its features (their schemas, arguments read,
// results written), the application's ToolCallback beans as tools, the
// HTTP transport of the protocol named, the stdio module's checks, the
// build switches.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../app/mcp_app.dart';
import '../spring_gen/app/mcp_app.spring.dart';
import '../support/build_switch.dart';

ApplicationContextRunner _runner([List<String> properties = const []]) =>
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiMcpServerAutoConfiguration)
        .withUserConfiguration(_library)
        .withPropertyValues([
          'spring.ai.mcp.server.enabled=true',
          'spring.ai.mcp.server.name=library',
          'spring.ai.mcp.server.version=2.0.0',
          ...properties,
        ]);

// The test application's bean of MCP methods, without the starter's
// modules its build imports.
final _library = BeanModule(
  'library',
  [
    for (final definition in $application.definitions)
      if (definition.name == 'libraryMcp') definition,
  ],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

Future<Map<String, Object?>> _result(
  McpServer server,
  String method, [
  Map<String, Object?>? params,
]) async {
  final answer = await server.handle(
    McpJsonRpcRequest(1, method, {
      ...?params,
      '_meta': {
        McpServer.protocolVersionKey: '2026-07-28',
        McpServer.clientCapabilitiesKey: const <String, Object?>{},
      },
    }),
  );
  expect(answer, isA<McpJsonRpcResponse>(), reason: '${answer?.toJson()}');
  return (answer! as McpJsonRpcResponse).result;
}

void main() {
  test("the server of the properties; the bean's MCP methods as its "
      'tools, with their schemas', () async {
    await _runner().runAsync((context) async {
      expect(context.startupFailure, isNull);
      final server = context.getBean<McpServer>();
      expect(server.serverInfo.name, 'library');
      expect(server.serverInfo.version, '2.0.0');
      final tools = (await _result(server, 'tools/list'))['tools']! as List;
      final byName = {for (final t in tools) (t as Map)['name']: t};
      expect(byName.keys, containsAll(['findBook', 'shelf']));
      expect(byName['findBook'], {
        'name': 'findBook',
        'description': 'Find a book by its ISBN',
        'inputSchema': {
          r'$schema': 'https://json-schema.org/draft/2020-12/schema',
          'type': 'object',
          'properties': {
            'isbn': {
              'type': 'string',
              'minLength': 10,
              'description': 'ISBN-10 or ISBN-13',
            },
          },
          'required': ['isbn'],
        },
      });
      final shelf = byName['shelf']!;
      expect(shelf['annotations'], {'readOnlyHint': true});
      expect((shelf['inputSchema']! as Map)['required'], ['name']);
      expect((shelf['outputSchema']! as Map)['type'], 'object');
      expect((shelf['outputSchema']! as Map)['properties'], {
        'name': {'type': 'string'},
        'books': {
          'type': 'array',
          'items': {'type': 'string'},
        },
      });
    });
  });

  test('a tool call: its arguments read, its context given, its text or '
      'JSON and structured content', () async {
    await _runner().runAsync((context) async {
      final server = context.getBean<McpServer>();
      final found = await _result(server, 'tools/call', {
        'name': 'findBook',
        'arguments': {'isbn': '9780441013593'},
      });
      expect(found['content'], [
        {'type': 'text', 'text': 'Dune (9780441013593)'},
      ]);
      expect(context.getBean<LibraryMcp>().calls, ['findBook(9780441013593)']);
      final shelf = await _result(server, 'tools/call', {
        'name': 'shelf',
        'arguments': {'name': 'sf', 'limit': 1},
      });
      expect(shelf['structuredContent'], {
        'name': 'sf',
        'books': ['Dune'],
      });
      expect(
        jsonDecode(
          ((shelf['content']! as List).single as Map)['text'] as String,
        ),
        {
          'name': 'sf',
          'books': ['Dune'],
        },
      );
      final missing = await server.handle(
        const McpJsonRpcRequest(2, 'tools/call', {
          'name': 'findBook',
          '_meta': {
            McpServer.protocolVersionKey: '2026-07-28',
            McpServer.clientCapabilitiesKey: <String, Object?>{},
          },
        }),
      );
      expect(
        (missing! as McpJsonRpcErrorResponse).error.message,
        'Missing argument: isbn',
      );
    });
  });

  test('resources, a template with its variable, a prompt with its '
      'arguments, completions', () async {
    await _runner().runAsync((context) async {
      final server = context.getBean<McpServer>();
      expect(server.resources.single.uri, 'library://catalog');
      expect(
        server.resourceTemplates.single.uriTemplate,
        'library://shelves/{name}',
      );
      final catalog = await _result(server, 'resources/read', {
        'uri': 'library://catalog',
      });
      expect(catalog['contents'], [
        {
          'uri': 'library://catalog',
          'mimeType': 'text/plain',
          'text': 'Dune, Solaris',
        },
      ]);
      final shelf = await _result(server, 'resources/read', {
        'uri': 'library://shelves/sf',
      });
      expect(
        jsonDecode(
          ((shelf['contents']! as List).single as Map)['text'] as String,
        ),
        {
          'name': 'sf',
          'books': ['Dune'],
        },
      );

      expect(server.prompts.single.toJson(), {
        'name': 'summarize',
        'description': 'Summarize a book for a reader',
        'arguments': [
          {'name': 'isbn', 'description': 'The ISBN', 'required': true},
          {'name': 'tone'},
        ],
      });
      final prompt = await _result(server, 'prompts/get', {
        'name': 'summarize',
        'arguments': {'isbn': '978', 'tone': 'warm'},
      });
      expect(prompt['messages'], [
        {
          'role': 'user',
          'content': {
            'type': 'text',
            'text': 'Summarize the book 978 in a warm tone.',
          },
        },
      ]);
      final completion = await _result(server, 'completion/complete', {
        'ref': {'type': 'ref/prompt', 'name': 'summarize'},
        'argument': {'name': 'isbn', 'value': '978044'},
      });
      expect(completion['completion'], {
        'values': ['9780441013593'],
      });
    });
  });

  test("the application's ToolCallback beans are tools too, unless "
      'tool-callback-converter is false', () async {
    final callback = FunctionToolCallback<Map<String, Object?>, String>(
      name: 'echo',
      function: (input, context) =>
          'echo ${input['text']} (${context?.values.containsKey('exchange')})',
      description: 'Echoes',
      inputSchema: const {
        'type': 'object',
        'properties': {
          'text': {'type': 'string'},
        },
      },
    );
    await _runner().withBean<ToolCallback>(() => callback).runAsync((
      context,
    ) async {
      final server = context.getBean<McpServer>();
      final echoed = await _result(server, 'tools/call', {
        'name': 'echo',
        'arguments': {'text': 'hi'},
      });
      expect(echoed['content'], [
        {'type': 'text', 'text': '"echo hi (true)"'},
      ]);
    });
    await _runner(['spring.ai.mcp.server.tool-callback-converter=false'])
        .withBean<ToolCallback>(() => callback)
        .runAsync((context) async {
          expect(
            [for (final t in context.getBean<McpServer>().tools) t.name],
            isNot(contains('echo')),
          );
        });
  });

  test('a tool that needs confirmation is not offered over MCP unless '
      'expose-tools-requiring-confirmation; then it is destructive', () async {
    final remove = FunctionToolCallback<Map<String, Object?>, String>(
      name: 'removeBook',
      function: (input, context) => 'removed',
      description: 'Removes a book from the library',
      inputSchema: const {'type': 'object'},
      metadata: const ToolMetadata(requiresConfirmation: true),
    );
    await _runner().withBean<ToolCallback>(() => remove).runAsync((
      context,
    ) async {
      expect(context.startupFailure, isNull);
      expect(
        [for (final t in context.getBean<McpServer>().tools) t.name],
        isNot(contains('removeBook')),
      );
    });
    await _runner([
      'spring.ai.mcp.server.expose-tools-requiring-confirmation=true',
    ]).withBean<ToolCallback>(() => remove).runAsync((context) async {
      final tool = context.getBean<McpServer>().tools.singleWhere(
        (t) => t.name == 'removeBook',
      );
      expect(tool.annotations?.destructiveHint, isTrue);
      expect(tool.annotations?.readOnlyHint, isFalse);
    });
  });

  test('the confirmation policy of the chat loop decides too: a tool of '
      'confirmation.tools or of a policy bean is not offered, a call a '
      'policy names by its arguments is refused', () async {
    ToolCallback tool(String name) =>
        FunctionToolCallback<Map<String, Object?>, String>(
          name: name,
          function: (input, context) => '$name done',
          description: 'A tool of the library',
          inputSchema: const {'type': 'object'},
        );
    final remove = tool('removeBook');
    final archive = tool('archiveShelf');
    final lend = tool('lendBook');
    final find = tool('findBook');
    final policy = ToolCallConfirmationPolicy(
      (call, metadata) =>
          call.name == 'archiveShelf' ||
          (call.name == 'lendBook' &&
              (jsonDecode(call.arguments) as Map)['copies'] != null),
    );
    ApplicationContextRunner runner([List<String> properties = const []]) =>
        _runner([
              'spring.ai.tools.confirmation.tools=removeBook',
              ...properties,
            ])
            .withBean<ToolCallback>(() => remove, name: 'remove')
            .withBean<ToolCallback>(() => archive, name: 'archive')
            .withBean<ToolCallback>(() => lend, name: 'lend')
            .withBean<ToolCallback>(() => find, name: 'find')
            .withBean<ToolCallConfirmationPolicy>(() => policy);
    await runner().runAsync((context) async {
      expect(context.startupFailure, isNull);
      final server = context.getBean<McpServer>();
      expect(
        [for (final t in server.tools) t.name],
        allOf(
          containsAll(['lendBook', 'findBook']),
          isNot(contains('removeBook')),
          isNot(contains('archiveShelf')),
        ),
      );
      final refused = await _result(server, 'tools/call', {
        'name': 'lendBook',
        'arguments': {'copies': 3},
      });
      expect(refused['isError'], isTrue);
      expect(
        jsonEncode(refused['content']),
        contains("requires a person's confirmation"),
      );
      final lent = await _result(server, 'tools/call', {
        'name': 'lendBook',
        'arguments': <String, Object?>{},
      });
      expect(lent['isError'], isNull);
    });
    await runner([
      'spring.ai.mcp.server.expose-tools-requiring-confirmation=true',
    ]).runAsync((context) async {
      final server = context.getBean<McpServer>();
      for (final name in ['removeBook', 'archiveShelf']) {
        final listed = server.tools.singleWhere((t) => t.name == name);
        expect(listed.annotations?.destructiveHint, isTrue, reason: name);
      }
      expect(
        server.tools.singleWhere((t) => t.name == 'findBook').annotations,
        isNull,
      );
      final lent = await _result(server, 'tools/call', {
        'name': 'lendBook',
        'arguments': {'copies': 3},
      });
      expect(lent['isError'], isNull);
    });
    await runner([
      'spring.ai.tools.confirmation.enabled=false',
    ]).runAsync((context) async {
      final names = [
        for (final t in context.getBean<McpServer>().tools) t.name,
      ];
      expect(names, isNot(contains('removeBook')));
      expect(names, isNot(contains('archiveShelf')));
    });
  });

  test('resource subscriptions are a capability and the largest body a '
      'limit of every protocol, not of modern only', () async {
    for (final protocol in ['streamable', 'modern']) {
      await _runner([
        'spring.ai.mcp.server.protocol=$protocol',
        'spring.ai.mcp.server.capabilities.resource-subscribe=true',
        'spring.ai.mcp.server.max-request-size=1024',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBean<McpServer>().resourceSubscribe, isTrue);
        expect(
          context.getBean<McpHttpServerTransport>().maxRequestSize,
          1024,
        );
      });
    }
    await _runner().runAsync((context) async {
      expect(context.getBean<McpServer>().resourceSubscribe, isFalse);
      expect(
        context.getBean<McpHttpServerTransport>().maxRequestSize,
        16 * 1024 * 1024,
      );
    });
  });

  test('a size or a limit of 0 or less stops the start, naming the '
      'property', () async {
    for (final property in [
      'spring.ai.mcp.server.max-sessions=0',
      'spring.ai.mcp.server.max-sessions-per-client=0',
      'spring.ai.mcp.server.max-resource-subscriptions=-1',
      'spring.ai.mcp.server.streamable-http.max-streams-per-session=0',
      'spring.ai.mcp.server.modern.max-listen-streams-per-client=0',
      'spring.ai.mcp.server.modern.max-listen-streams=-5',
      'spring.ai.mcp.server.max-request-size=0',
      'spring.ai.mcp.server.modern.page-size=0',
    ]) {
      await _runner([property]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains(property.substring(0, property.indexOf('='))),
            contains('must be greater than 0'),
          ),
          reason: property,
        );
      });
    }
  });

  test("a ToolCallback bean's exception reaches the client as the "
      "application's ToolExecutionExceptionProcessor says", () async {
    final failing = FunctionToolCallback<Map<String, Object?>, String>(
      name: 'shelve',
      function: (input, context) =>
          throw const FormatException('no shelf for 978-0'),
      description: 'Shelves a book',
      inputSchema: const {'type': 'object'},
    );
    await _runner().withBean<ToolCallback>(() => failing).runAsync((
      context,
    ) async {
      final result = await _result(
        context.getBean<McpServer>(),
        'tools/call',
        {'name': 'shelve'},
      );
      expect(result['isError'], isTrue);
      expect(result['content'], [
        {'type': 'text', 'text': 'no shelf for 978-0'},
      ]);
    });
  });

  test('an exception without a text of its own reaches the client as a '
      "generic message, not as Dart's Instance of", () async {
    final failing = FunctionToolCallback<Map<String, Object?>, String>(
      name: 'restock',
      function: (input, context) => throw _NoStock(),
      description: 'Restocks a book',
      inputSchema: const {'type': 'object'},
    );
    await _runner().withBean<ToolCallback>(() => failing).runAsync((
      context,
    ) async {
      final result = await _result(
        context.getBean<McpServer>(),
        'tools/call',
        {'name': 'restock'},
      );
      expect(result['isError'], isTrue);
      expect(result['content'], [
        {
          'type': 'text',
          'text': 'Exception occurred in tool: restock (_NoStock)',
        },
      ]);
    });
  });

  test("an MCP client's tools are not the server's unless "
      'expose-mcp-client-tools', () async {
    final client = McpClient(
      'other',
      _NoTransport(),
      clientInfo: const McpImplementation(name: 'library', version: '1'),
    );
    final remote = McpToolCallback(
      client,
      const McpToolDefinition(
        name: 'delete_all',
        inputSchema: {'type': 'object'},
      ),
    );
    final provider = McpToolCallbackProvider(const []);
    await _runner()
        .withBean<ToolCallback>(() => remote)
        .withBean<McpToolCallbackProvider>(() => provider)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          expect(
            [for (final t in context.getBean<McpServer>().tools) t.name],
            isNot(contains('delete_all')),
          );
        });
    await _runner(['spring.ai.mcp.server.expose-mcp-client-tools=true'])
        .withBean<ToolCallback>(() => remote)
        .runAsync((context) async {
          expect(
            [for (final t in context.getBean<McpServer>().tools) t.name],
            contains('delete_all'),
          );
        });
  });

  test('the HTTP transport of the protocol and the endpoint named; none on '
      'stdio', () async {
    await _runner([
      'spring.ai.mcp.server.protocol=modern',
      'spring.ai.mcp.server.modern.mcp-endpoint=/ai/mcp',
      'spring.ai.mcp.server.allowed-origins=https://app.test',
    ]).runAsync((context) async {
      final transport = context.getBean<McpHttpServerTransport>();
      expect(transport.protocol, McpHttpProtocol.modern);
      expect(transport.endpoint, '/ai/mcp');
      expect(transport.allowedOrigins.allowedOrigins, ['https://app.test']);
      expect(context.getBeanNamesForType<HandlerMapping>(), [
        'mcpHttpServerTransport',
      ]);
      expect(transport.maxSessionsPerClient, 100);
      expect(transport.maxStreamsPerSession, 2);
      expect(transport.maxListenStreamsPerClient, 16);
      expect(context.getBean<McpServer>().maxResourceSubscriptions, 100);
    });
    await _runner([
      'spring.ai.mcp.server.max-sessions-per-client=3',
      'spring.ai.mcp.server.max-resource-subscriptions=4',
      'spring.ai.mcp.server.streamable-http.max-streams-per-session=1',
      'spring.ai.mcp.server.modern.max-listen-streams-per-client=5',
    ]).runAsync((context) async {
      final transport = context.getBean<McpHttpServerTransport>();
      expect(transport.maxSessionsPerClient, 3);
      expect(transport.maxStreamsPerSession, 1);
      expect(transport.maxListenStreamsPerClient, 5);
      expect(context.getBean<McpServer>().maxResourceSubscriptions, 4);
    });
    await _runner(['spring.ai.mcp.server.stdio=true']).runAsync((
      context,
    ) async {
      expect(context.getBeanNamesForType<McpHttpServerTransport>(), isEmpty);
    });
  });

  test('the capabilities of the properties', () async {
    await _runner([
      'spring.ai.mcp.server.capabilities.prompt=false',
      'spring.ai.mcp.server.tool-change-notification=false',
    ]).runAsync((context) async {
      expect(context.getBean<McpServer>().capabilities.toJson(), {
        'logging': <String, Object?>{},
        'completions': <String, Object?>{},
        'resources': {'listChanged': true},
        'tools': <String, Object?>{},
      });
    });
  });

  test('stdio refuses to start unless the logs and the banner stay off '
      'stdout', () async {
    await _runner([
          'spring.ai.mcp.server.stdio=true',
        ])
        .withAutoConfiguration(
          springBootStarterAiMcpServerStdioAutoConfiguration,
        )
        .runAsync((context) async {
          expect(
            '${context.startupFailure}',
            contains('logging.console.target: stderr'),
          );
        });
  });

  test('the build switches: spring.ai.mcp.server.enabled, then '
      'spring.ai.mcp.server.stdio', () {
    expect(
      buildSwitch('springBootStarterAiMcpServerAutoConfiguration'),
      contains('build: _mcpServer'),
    );
    expect(
      buildSwitch('springBootStarterAiMcpServerStdioAutoConfiguration'),
      allOf(
        contains("'spring.ai.mcp.server.stdio'"),
        contains('whenMissing: BuildInclusion.never'),
        contains('parents: [_mcpServer]'),
      ),
    );
  });

  test('a server only where one can run: the MCP server native only, and '
      'a browser build with the property true stops its start', () async {
    for (final module in [
      'springBootStarterAiMcpServerAutoConfiguration',
      'springBootStarterAiMcpServerStdioAutoConfiguration',
    ]) {
      expect(
        buildSwitch(module),
        contains('platform: ModulePlatform.native'),
        reason: module,
      );
    }
    expect(
      buildSwitch('springBootStarterAiMcpServerBrowserAutoConfiguration'),
      allOf(
        contains('platform: ModulePlatform.web'),
        contains('build: _mcpServer'),
      ),
    );
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiMcpServerBrowserAutoConfiguration,
        )
        .runAsync((context) async {
          expect(
            '${context.startupFailure}',
            allOf(
              contains(
                'spring.ai.mcp.server.enabled is true in a browser '
                'build',
              ),
              contains('listens on no port'),
            ),
          );
        });
  });
}

// A transport no test sends on.
final class _NoTransport implements McpClientTransport {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

/// An exception without a text of its own.
final class _NoStock implements Exception {}
