// The MCP client of spring.ai.mcp.client.*: the beans' @McpSampling,
// @McpElicitation, @McpLogging, @McpProgress and @McpToolListChanged
// methods as the handlers of the connections they name (unless
// annotation-scanner.enabled is false), the McpClientCustomizer beans,
// root-change-notification, the 2026-07-28 connections (not initialized
// at startup, their call-timeout, their tools named <connection>_<tool>,
// a legacy filter without a modern one refused), the tool context
// converter bean, stdio.servers-configuration.
import 'dart:async';
import 'dart:io' show Directory, File;

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../app/mcp_app.dart';
import '../spring_gen/app/mcp_app.spring.dart';
import '../support/mcp_bridge.dart';

const _object = <String, Object?>{'type': 'object'};

McpServer _books() => McpServer(
  const McpImplementation(name: 'books', version: '2.0.0'),
  tools: [
    McpToolSpecification(
      const McpToolDefinition(name: 'find_book', inputSchema: _object),
      (context, arguments) async {
        context
          ..log(McpLoggingLevel.warning, 'slow shelf')
          ..progress(1, total: 1);
        final sampled = await context.createMessage(
          McpCreateMessageRequest([
            McpSamplingMessage.text(McpRole.user, 'Summarize Dune'),
          ], maxTokens: 10),
        );
        final who = await context.elicit(const McpElicitRequest('Name?'));
        return McpCallToolResult.text(
          '${(sampled.content.single as McpTextContent).text}, '
          '${who.content?['name']}',
        );
      },
    ),
  ],
);

// The test application's client handlers, without the starter's modules
// its build imports.
final _handlers = BeanModule(
  'handlers',
  [
    for (final definition in $application.definitions)
      if (definition.name == 'booksClientHandlers') definition,
  ],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

ApplicationContextRunner _runner(
  HttpTransport http, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiMcpClientAutoConfiguration)
    .withPropertyValues([
      'spring.ai.mcp.client.enabled=true',
      'spring.ai.mcp.client.name=shop',
      'spring.ai.mcp.client.streamable-http.connections.books.url=http://books.test',
      ...properties,
    ])
    .withBean<HttpTransport>(() => http);

void main() {
  test("the beans' client handler methods answer and consume for the "
      'connection they name; the client declares sampling and '
      'elicitation', () async {
    final server = _books();
    await _runner(
      McpServerBridge(McpHttpServerTransport(server)),
      ['spring.ai.mcp.client.streamable-http.connections.books.listen=true'],
    ).withUserConfiguration(_handlers).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final registry = context.getBean<McpClientHandlerRegistry>();
      expect(registry.hasHandlers('books', McpSampling), isTrue);
      expect(registry.hasHandlers('maps', McpSampling), isFalse);
      expect(registry.hasHandlers('maps', McpToolListChanged), isTrue);
      final client = context.getBean<McpClients>()['books'];
      expect(client.capabilities.toJson(), {
        'sampling': <String, Object?>{},
        'elicitation': <String, Object?>{},
      });
      await client.setLoggingLevel(McpLoggingLevel.info);
      final result = await client.callTool('find_book', {});
      expect(
        (result.content.single as McpTextContent).text,
        'Sampled: Summarize Dune, Ana',
      );
      final handlers = context.getBean<BooksClientHandlers>();
      expect(handlers.messages.single.data, 'slow shelf');
      expect(handlers.progress.single.progress, 1);
      server.addTool(
        McpToolSpecification(
          const McpToolDefinition(name: 'shelf', inputSchema: _object),
          (context, arguments) => McpCallToolResult.text('shelf'),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        [for (final t in handlers.tools.last) t.name],
        [
          'find_book',
          'shelf',
        ],
      );
    });
  });

  test('annotation-scanner.enabled: false leaves the methods out', () async {
    await _runner(McpServerBridge(McpHttpServerTransport(_books())), [
      'spring.ai.mcp.client.annotation-scanner.enabled=false',
    ]).withUserConfiguration(_handlers).runAsync((context) async {
      expect(context.startupFailure, isNull);
      expect(
        context.getBeanNamesForType<McpClientHandlerRegistry>(),
        isEmpty,
      );
      expect(
        context.getBean<McpClients>()['books'].capabilities.json,
        isEmpty,
      );
    });
  });

  test('an McpClientCustomizer bean sets the roots; '
      'root-change-notification decides their listChanged', () async {
    final roots = McpClientCustomizer.of((name, spec) {
      spec.roots = [McpRoot('file:///srv/$name')];
    });
    await _runner(McpServerBridge(McpHttpServerTransport(_books())))
        .withBean<McpClientCustomizer>(() => roots)
        .runAsync((context) async {
          final client = context.getBean<McpClients>()['books'];
          expect(client.roots!.single.uri, 'file:///srv/books');
          expect(client.capabilities.json['roots'], {'listChanged': true});
          expect(client.rootChangeNotification, isTrue);
        });
    await _runner(McpServerBridge(McpHttpServerTransport(_books())), [
      'spring.ai.mcp.client.root-change-notification=false',
      'spring.ai.mcp.client.request-timeout=3s',
    ]).withBean<McpClientCustomizer>(() => roots).runAsync((context) async {
      final client = context.getBean<McpClients>()['books'];
      expect(client.capabilities.json['roots'], <String, Object?>{});
      expect(client.requestTimeout, const Duration(seconds: 3));
    });
  });

  group('2026-07-28 connections', () {
    List<String> modern([List<String> more = const []]) => [
      'spring.ai.mcp.client.streamable-http.connections.books.protocol=modern',
      ...more,
    ];
    HttpTransport bridge() => McpServerBridge(
      McpHttpServerTransport(_books(), protocol: McpHttpProtocol.modern),
    );

    test('not initialized at startup; their client info the client name; '
        'their call-timeout', () async {
      final http = McpServerBridge(
        McpHttpServerTransport(_books(), protocol: McpHttpProtocol.modern),
      );
      await _runner(
        http,
        modern([
          'spring.ai.mcp.client.toolcallback.enabled=false',
          'spring.ai.mcp.client.modern.call-timeout=5s',
        ]),
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final client = context.getBean<McpClients>()['books'];
        expect(client.isInitialized, isFalse);
        expect(http.requests, isEmpty);
        expect(client.clientInfo.name, 'shop');
        expect(client.callTimeout, const Duration(seconds: 5));
      });
    });

    test('their tools named <connection>_<tool>, the tool context '
        "converter bean's", () async {
      await _runner(bridge(), modern())
          .withBean<ToolContextToMcpMetaConverter>(
            () => ToolContextToMcpMetaConverter.noOp,
          )
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final tools = context.getBean<McpToolCallbackProvider>();
            expect(tools.clients, isEmpty);
            expect(tools.metaConverter, ToolContextToMcpMetaConverter.noOp);
            expect(tools.modern!.metaConverter, tools.metaConverter);
            expect(
              [
                for (final t in await tools.resolveToolCallbacks())
                  t.definition.name,
              ],
              ['books_find_book'],
            );
          });
    });

    test('an McpToolFilter bean without an McpModernToolFilter fails the '
        'startup; with one, it filters them', () async {
      final legacy = McpToolFilter.of((client, tool) => true);
      await _runner(
        bridge(),
        modern(),
      ).withBean<McpToolFilter>(() => legacy).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('Define a McpModernToolFilter bean'),
        );
      });
      await _runner(bridge(), modern())
          .withBean<McpToolFilter>(() => legacy)
          .withBean<McpModernToolFilter>(
            () => McpModernToolFilter.of((connection, tool) => false),
          )
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(
              await context
                  .getBean<McpToolCallbackProvider>()
                  .resolveToolCallbacks(),
              isEmpty,
            );
          });
    });
  });

  test('stdio.servers-configuration: the servers of a Claude Desktop '
      'file, a connection of the same name the properties win', () async {
    final directory = Directory.systemTemp.createTempSync('mcp_servers');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/servers.json')
      ..writeAsStringSync('''
{"mcpServers": {
  "files": {"command": "npx", "args": ["-y", "server-files"],
            "env": {"ROOT": "/srv"}},
  "maps": {"command": "maps-server"}
}}''');
    await _runner(McpServerBridge(McpHttpServerTransport(_books())), [
      'spring.ai.mcp.client.initialized=false',
      'spring.ai.mcp.client.toolcallback.enabled=false',
      'spring.ai.mcp.client.stdio.servers-configuration=file:${file.path}',
      'spring.ai.mcp.client.stdio.connections.maps.command=other-maps',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final clients = context.getBean<McpClients>();
      final files = clients['files'].transport as McpStdioClientTransport;
      expect(files.command, 'npx');
      expect(files.arguments, ['-y', 'server-files']);
      expect(files.environment, {'ROOT': '/srv'});
      expect(files.inheritEnvironment, isFalse);
      expect(files.maxMessageSize, 16 * 1024 * 1024);
      expect(
        (clients['maps'].transport as McpStdioClientTransport).command,
        'other-maps',
      );
    });
  });

  test('stdio.inherit-environment and max-message-size reach the '
      'transports', () async {
    await _runner(McpServerBridge(McpHttpServerTransport(_books())), [
      'spring.ai.mcp.client.initialized=false',
      'spring.ai.mcp.client.toolcallback.enabled=false',
      'spring.ai.mcp.client.max-message-size=65536',
      'spring.ai.mcp.client.stdio.inherit-environment=true',
      'spring.ai.mcp.client.stdio.connections.files.command=files-server',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final files =
          context.getBean<McpClients>()['files'].transport
              as McpStdioClientTransport;
      expect(files.inheritEnvironment, isTrue);
      expect(files.maxMessageSize, 65536);
    });
  });

  test('a max-message-size of 0 or less stops the start, naming the '
      'property', () async {
    for (final size in ['0', '-1']) {
      await _runner(McpServerBridge(McpHttpServerTransport(_books())), [
        'spring.ai.mcp.client.max-message-size=$size',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains('spring.ai.mcp.client.max-message-size'),
            contains('must be greater than 0'),
          ),
          reason: size,
        );
      });
    }
  });
}
