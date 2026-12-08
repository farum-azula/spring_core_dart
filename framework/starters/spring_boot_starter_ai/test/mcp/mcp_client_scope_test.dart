// The client scopes of the 2026-07-28 connections, as Spring AI 2.1's
// client-scope: per-request (a new client each time the tools are
// resolved, a private listing never kept, a public one with ttlMs kept
// for every request, each call through the client of its request),
// shared (one client, its listing kept for ttlMs, dropped when the
// server says its tools changed), custom (the application's scope picks
// the client; without one, or with a client of another connection, a
// StateError). The properties and the startup check, the customizers run
// for each new client, and a ChatClient that resolves the tools for each
// request.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../support/mcp_bridge.dart';

const _shop = McpImplementation(name: 'shop', version: '1.0.0');

final Uri _url = Uri.parse('http://library.test/mcp');

const _books = 'spring.ai.mcp.client.streamable-http.connections.books';

McpToolSpecification _tool(String name) => McpToolSpecification(
  McpToolDefinition(name: name, inputSchema: const {'type': 'object'}),
  (context, arguments) => McpCallToolResult.text('$name done'),
);

McpServer _server({
  Duration listTtl = Duration.zero,
  McpCacheScope listCacheScope = McpCacheScope.private,
}) => McpServer(
  const McpImplementation(name: 'library', version: '1.0.0'),
  tools: [_tool('find')],
  listTtl: listTtl,
  listCacheScope: listCacheScope,
);

int _listings(McpServerBridge bridge) => [
  for (final request in bridge.requests)
    if (request.headers['mcp-method'] == 'tools/list') request,
].length;

/// The clients of one connection to [bridge], each kept in [made].
final class _Clients {
  _Clients(this.bridge, {this.listen = false});

  final McpServerBridge bridge;
  final bool listen;
  final made = <McpClient>[];
  final headers = McpToolParamHeaders();

  McpClient call() {
    final client = McpClient(
      'books',
      McpStreamableHttpClientTransport(
        _url,
        bridge,
        modern: true,
        listen: listen && made.isEmpty,
        toolParamHeaders: headers,
      ),
      clientInfo: _shop,
      protocol: McpClientProtocol.modern,
    );
    made.add(client);
    return client;
  }
}

McpClient _clientOf(ToolCallback callback) =>
    (callback as McpModernToolCallback).client;

void main() {
  group('per-request', () {
    test('a new client each time the tools are resolved, and each call '
        'through the client of its request; no listing kept without a '
        'ttlMs, nor a private one', () async {
      for (final scope in [McpCacheScope.private, McpCacheScope.public]) {
        final bridge = McpServerBridge(
          McpHttpServerTransport(
            _server(
              listTtl: scope == McpCacheScope.private
                  ? const Duration(minutes: 1)
                  : Duration.zero,
              listCacheScope: scope,
            ),
            protocol: McpHttpProtocol.modern,
          ),
        );
        final clients = _Clients(bridge);
        final provider = McpModernToolCallbackProvider([
          McpModernConnection(clients(), newClient: clients.call),
        ]);
        final first = await provider.resolveToolCallbacks();
        final second = await provider.resolveToolCallbacks();
        expect(clients.made, hasLength(3), reason: '$scope');
        expect(_clientOf(first.single), same(clients.made[1]));
        expect(_clientOf(second.single), same(clients.made[2]));
        expect(_listings(bridge), 2, reason: '$scope');
        expect(await second.single.call('{}'), contains('find done'));
        // The application's client asked nothing at startup.
        expect(clients.made.first.isInitialized, isFalse);
        expect(provider.toolCallbacks, isEmpty);
      }
    });

    test('a public listing with a ttlMs is kept for every request; the '
        'tools are known without waiting then', () async {
      final bridge = McpServerBridge(
        McpHttpServerTransport(
          _server(
            listTtl: const Duration(minutes: 1),
            listCacheScope: McpCacheScope.public,
          ),
          protocol: McpHttpProtocol.modern,
        ),
      );
      final clients = _Clients(bridge);
      final provider = McpModernToolCallbackProvider([
        McpModernConnection(clients(), newClient: clients.call),
      ]);
      await provider.resolveToolCallbacks();
      final again = await provider.resolveToolCallbacks();
      expect(_listings(bridge), 1);
      expect(_clientOf(again.single), same(clients.made.last));
      expect(await again.single.call('{}'), contains('find done'));
      expect(
        [
          for (final t in provider.toolCallbacks) t.definition.name,
        ],
        ['books_find'],
      );
      await provider.refresh();
      await provider.resolveToolCallbacks();
      expect(_listings(bridge), 2);
    });
  });

  group('shared', () {
    test('one client for every request, its private listing kept for its '
        'ttlMs and dropped when the server says its tools changed', () async {
      final server = _server(listTtl: const Duration(minutes: 1));
      final bridge = McpServerBridge(
        McpHttpServerTransport(server, protocol: McpHttpProtocol.modern),
      );
      final clients = _Clients(bridge, listen: true);
      final shared = clients();
      final provider = McpModernToolCallbackProvider([
        McpModernConnection.shared(shared),
      ]);
      await provider.afterPropertiesSet();
      addTearDown(provider.destroy);
      addTearDown(shared.close);
      await shared.initialize();

      final first = await provider.resolveToolCallbacks();
      final second = await provider.resolveToolCallbacks();
      expect(clients.made, [shared]);
      expect(_clientOf(first.single), same(shared));
      expect(_clientOf(second.single), same(shared));
      expect(_listings(bridge), 1);
      expect(
        [
          for (final t in provider.toolCallbacks) t.definition.name,
        ],
        ['books_find'],
      );

      final changed = shared.notifications.firstWhere(
        (n) => n.method == McpServer.toolsListChanged,
      );
      server.addTool(_tool('reserve'));
      await changed;
      final third = await provider.resolveToolCallbacks();
      expect(_listings(bridge), 2);
      expect(
        [for (final t in third) t.definition.name],
        [
          'books_find',
          'books_reserve',
        ],
      );
    });
  });

  group('custom', () {
    test("the application's scope picks the client: one kept for each "
        "user keeps its private listing; another connection's client, "
        'or no scope, is a StateError', () async {
      final bridge = McpServerBridge(
        McpHttpServerTransport(
          _server(listTtl: const Duration(minutes: 1)),
          protocol: McpHttpProtocol.modern,
        ),
      );
      final clients = _Clients(bridge);
      var user = 'ana';
      final kept = <String, McpClient>{};
      final provider = McpModernToolCallbackProvider(
        [
          McpModernConnection(
            clients(),
            newClient: clients.call,
            scope: McpClientScope.custom,
          ),
        ],
        clientScope: McpModernClientScope.of(
          (connection, clientFactory) =>
              kept.putIfAbsent('${connection.name}/$user', clientFactory),
        ),
      );
      final ana = await provider.resolveToolCallbacks();
      final anaAgain = await provider.resolveToolCallbacks();
      expect(_clientOf(anaAgain.single), same(_clientOf(ana.single)));
      expect(_listings(bridge), 1);
      user = 'bob';
      final bob = await provider.resolveToolCallbacks();
      expect(_clientOf(bob.single), isNot(same(_clientOf(ana.single))));
      expect(_listings(bridge), 2);

      final other = McpModernToolCallbackProvider(
        [
          McpModernConnection(
            clients(),
            newClient: clients.call,
            scope: McpClientScope.custom,
          ),
        ],
        clientScope: McpModernClientScope.of(
          (connection, clientFactory) => clients.made.first,
        ),
      );
      await expectLater(
        other.resolveToolCallbacks(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('must return a client its clientFactory made'),
          ),
        ),
      );
      expect(
        () => McpModernToolCallbackProvider([
          McpModernConnection(
            clients(),
            newClient: clients.call,
            scope: McpClientScope.custom,
          ),
        ]),
        throwsStateError,
      );
    });
  });

  group('auto-configuration', () {
    ApplicationContextRunner runner(
      HttpTransport http, [
      List<String> properties = const [],
    ]) => const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiMcpClientAutoConfiguration)
        .withPropertyValues([
          'spring.ai.mcp.client.enabled=true',
          '$_books.url=http://library.test',
          '$_books.protocol=modern',
          ...properties,
        ])
        .withBean<HttpTransport>(() => http);

    McpServerBridge bridge() => McpServerBridge(
      McpHttpServerTransport(_server(), protocol: McpHttpProtocol.modern),
    );

    test('per-request by default: the customizers run for each new client; '
        'shared and custom of the property; custom without a scope bean '
        'stops the startup', () async {
      var customized = 0;
      await runner(bridge())
          .withBean<McpClientCustomizer>(
            () => McpClientCustomizer.of((name, spec) => customized++),
          )
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final connection = context
                .getBean<McpClients>()
                .modernConnections
                .single;
            expect(connection.scope, McpClientScope.perRequest);
            expect(customized, 1);
            final tools = context.getBean<McpToolCallbackProvider>();
            await tools.resolveToolCallbacks();
            await tools.resolveToolCallbacks();
            expect(customized, 3);
          });
      await runner(bridge(), [
        '$_books.client-scope=per-request',
      ]).runAsync((context) async {
        expect(
          context.getBean<McpClients>().modernConnections.single.scope,
          McpClientScope.perRequest,
        );
      });
      await runner(bridge(), [
        '$_books.client-scope=shared',
      ]).runAsync((context) async {
        final connection = context
            .getBean<McpClients>()
            .modernConnections
            .single;
        expect(connection.scope, McpClientScope.shared);
        final tools = await context
            .getBean<McpToolCallbackProvider>()
            .resolveToolCallbacks();
        expect(_clientOf(tools.single), same(connection.client));
      });
      const custom = [
        '$_books.client-scope=custom',
      ];
      await runner(bridge(), custom).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('sets client-scope=custom, but no McpModernClientScope'),
        );
      });
      await runner(bridge(), custom)
          .withBean<McpModernClientScope>(
            () => McpModernClientScope.of(
              (connection, clientFactory) => clientFactory(),
            ),
          )
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(
              await context
                  .getBean<McpToolCallbackProvider>()
                  .resolveToolCallbacks(),
              hasLength(1),
            );
          });
    });

    test('a ChatClient resolves the tools for each request, those of '
        'defaultTools too', () async {
      await runner(bridge()).runAsync((context) async {
        final tools = context.getBean<McpToolCallbackProvider>();
        final model = MockChatModel()
          ..respond('one')
          ..respond('two');
        final chat = ChatClient.builder(model).defaultTools([tools]).build();
        await chat.prompt('First').call().content();
        final first = model.lastPrompt.options!.toolCallbacks.single;
        await chat.prompt('Second').call().content();
        final second = model.lastPrompt.options!.toolCallbacks.single;
        expect(first.definition.name, 'books_find');
        expect(_clientOf(second), isNot(same(_clientOf(first))));
      });
    });
  });
}
