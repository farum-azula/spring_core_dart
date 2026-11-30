// The MCP server's options of spring.ai.mcp.server.*: request-timeout,
// tool-response-mime-type, the modern cache scopes, page-size (the
// modern protocol only) and subscriptions, the McpServerCustomizer beans,
// annotation-scanner.enabled; the attributes of @McpTool, @McpToolParam,
// @McpResource and @McpPrompt end to end (x-mcp-header, _meta, required
// capabilities, annotations, cache hints) and McpMeta; a header that
// cannot be one.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/app/mcp_app.spring.dart';

BeanModule _beans(List<String> names) => BeanModule(
  'beans',
  [
    for (final definition in $application.definitions)
      if (names.contains(definition.name)) definition,
  ],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

ApplicationContextRunner _runner([List<String> properties = const []]) =>
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiMcpServerAutoConfiguration)
        .withPropertyValues([
          'spring.ai.mcp.server.enabled=true',
          ...properties,
        ]);

Map<String, Object?> _meta([
  Map<String, Object?> capabilities = const {},
  Map<String, Object?> more = const {},
]) => {
  McpServer.protocolVersionKey: '2026-07-28',
  McpServer.clientCapabilitiesKey: capabilities,
  ...more,
};

Future<McpJsonRpcMessage> _modern(
  McpServer server,
  String method, [
  Map<String, Object?> params = const {},
  Map<String, Object?> meta = const {},
]) async => (await server.handle(
  McpJsonRpcRequest(1, method, {
    ...params,
    '_meta': meta.isEmpty ? _meta() : meta,
  }),
))!;

Map<String, Object?> _result(McpJsonRpcMessage message) {
  expect(message, isA<McpJsonRpcResponse>(), reason: '${message.toJson()}');
  return (message as McpJsonRpcResponse).result;
}

void main() {
  test('request-timeout, tool-response-mime-type, the modern cache '
      'scopes, page-size and subscriptions', () async {
    final picture = _Picture();
    await _runner([
      'spring.ai.mcp.server.protocol=modern',
      'spring.ai.mcp.server.request-timeout=7s',
      'spring.ai.mcp.server.tool-response-mime-type.picture=image/png',
      'spring.ai.mcp.server.modern.discover-cache-scope=public',
      'spring.ai.mcp.server.modern.list-cache-scope=public',
      'spring.ai.mcp.server.modern.page-size=1',
      'spring.ai.mcp.server.modern.subscriptions=false',
    ]).withBean<ToolCallback>(() => picture).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final server = context.getBean<McpServer>();
      expect(server.requestTimeout, const Duration(seconds: 7));
      expect(server.discoverCacheScope, McpCacheScope.public);
      expect(server.listCacheScope, McpCacheScope.public);
      expect(server.pageSize, 1);
      expect(context.getBean<McpHttpServerTransport>().subscriptions, isFalse);
      final call = _result(
        await _modern(server, 'tools/call', {'name': 'picture'}),
      );
      expect(call['content'], [
        {'type': 'image', 'data': 'iVBORw0KGgo', 'mimeType': 'image/png'},
      ]);
    });
    await _runner([
      'spring.ai.mcp.server.modern.page-size=1',
    ]).runAsync((context) async {
      final server = context.getBean<McpServer>();
      expect(server.pageSize, isNull, reason: 'a modern property');
      expect(server.requestTimeout, const Duration(seconds: 20));
      expect(server.listCacheScope, McpCacheScope.private);
    });
  });

  test('an McpServerCustomizer bean changes the server before it is '
      'made', () async {
    await _runner()
        .withBean<McpServerCustomizer>(
          () => McpServerCustomizer.of(
            (spec) => spec
              ..instructions = 'Ask about books.'
              ..rootsChangeHandlers.add((context, roots) {}),
          ),
        )
        .runAsync((context) async {
          final server = context.getBean<McpServer>();
          expect(server.instructions, 'Ask about books.');
          expect(server.rootsChangeHandlers, hasLength(1));
        });
  });

  test(
    'annotation-scanner.enabled: false leaves the MCP methods out',
    () async {
      await _runner(['spring.ai.mcp.server.annotation-scanner.enabled=false'])
          .withUserConfiguration(_beans(['libraryMcp']))
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(context.getBean<McpServer>().tools, isEmpty);
            expect(
              context.getBeanNamesForType<McpAnnotationPostProcessor>(),
              isEmpty,
            );
          });
    },
  );

  test('the 2026-07-28 attributes: the header in the schema, _meta, the '
      "required capabilities, McpMeta, a resource's annotations and cache "
      'hints, a prompt', () async {
    await _runner().withUserConfiguration(_beans(['archiveMcp'])).runAsync((
      context,
    ) async {
      expect(context.startupFailure, isNull);
      final server = context.getBean<McpServer>();
      final tool = server.toolDefinition('findIn')!;
      expect(tool.meta, {'ui': 'compact'});
      expect((tool.inputSchema['properties']! as Map)['region'], {
        'type': 'string',
        'description': 'The region',
        'x-mcp-header': 'region',
      });
      expect(
        (tool.inputSchema['properties']! as Map).keys,
        ['region', 'isbn'],
        reason: 'McpMeta is no argument',
      );
      final refused = await _modern(server, 'tools/call', {
        'name': 'findIn',
        'arguments': {'region': 'EU', 'isbn': '978'},
      });
      expect(
        (refused as McpJsonRpcErrorResponse).error.code,
        McpError.missingRequiredClientCapability,
      );
      final found = _result(
        await _modern(
          server,
          'tools/call',
          {
            'name': 'findIn',
            'arguments': {'region': 'EU', 'isbn': '978'},
          },
          _meta(
            {'elicitation': <String, Object?>{}},
            {'tenant': 'acme'},
          ),
        ),
      );
      expect(found['content'], [
        {'type': 'text', 'text': '978 in EU (acme)'},
      ]);

      final resource = server.resources.single;
      expect(resource.toJson(), {
        'uri': 'archive://index',
        'name': 'index',
        'mimeType': 'text/plain',
        'annotations': {
          'audience': ['assistant'],
          'priority': 0.8,
          'lastModified': '2026-11-29T10:00:00Z',
        },
        '_meta': {'source': 'archive'},
      });
      final read = _result(
        await _modern(server, 'resources/read', {'uri': 'archive://index'}),
      );
      expect([read['ttlMs'], read['cacheScope']], [60000, 'public']);

      expect(server.prompts.single.meta, {'kind': 'ask'});
      final prompt = await _modern(server, 'prompts/get', {
        'name': 'ask',
        'arguments': {'topic': 'Dune'},
      });
      expect(
        (prompt as McpJsonRpcErrorResponse).error.data,
        {
          'requiredCapabilities': {'sampling': <String, Object?>{}},
        },
      );
    });
  });

  test('a header that is not a string, an integer or a boolean fails the '
      'startup', () {
    final method = IntrospectedMethod<Object>(
      'tagged',
      parameters: const [
        IntrospectedParameter(
          'tags',
          type: ClassType<List<String>>(),
          isRequired: true,
          annotations: [McpToolParam(header: true)],
        ),
      ],
      invoke: (bean, arguments) => 'ok',
      annotations: const [McpTool(description: 'Tags')],
    );
    expect(
      () => McpAnnotatedSpecifications.of(Object(), [method], ObjectMapper()),
      throwsA(
        isA<ArgumentError>().having(
          (e) => '${e.message}',
          'message',
          contains('only a string, an integer or a boolean'),
        ),
      ),
    );
  });
}

// A tool whose text is a picture's base64.
final class _Picture implements ToolCallback {
  @override
  final definition = const ToolDefinition(
    name: 'picture',
    description: 'A picture',
    inputSchema: {'type': 'object'},
  );

  @override
  ToolMetadata get metadata => const ToolMetadata();

  @override
  Future<String> call(String arguments, [ToolContext? context]) async =>
      'iVBORw0KGgo';
}
