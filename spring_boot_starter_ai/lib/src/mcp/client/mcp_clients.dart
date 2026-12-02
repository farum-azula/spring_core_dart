import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show DisposableBean, InitializingBean, SpringLog;
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_tool_callbacks.dart';

/// The application's MCP clients, one per connection of
/// `spring.ai.mcp.client.*`: those of the revisions before 2026-07-28
/// initialized at startup (with [initializeAtStart]; a server that does
/// not answer is logged and initialized on its first request), those of
/// 2026-07-28 contacted on their first request (they have no handshake),
/// but a connection that listens, whose stream is opened at startup
/// without waiting for the server; all closed together with the
/// application.
///
/// A 2026-07-28 connection's client here is the application's, outside
/// any request; the clients of its requests are as its
/// [modernConnections] scope says (`client-scope`).
///
/// Spring AI (Java): the `mcpAsyncClients` list bean of
/// `McpClientAutoConfiguration` and the modern connections of
/// `McpClientModernAutoConfiguration`.
final class McpClients implements InitializingBean, DisposableBean {
  /// The clients [clients]; a 2026-07-28 one without a connection of
  /// [modernConnections] serves every request of its connection (shared).
  McpClients(
    List<McpClient> clients, {
    this.initializeAtStart = true,
    List<McpModernConnection> modernConnections = const [],
  }) : clients = List.unmodifiable(clients),
       modernConnections = List.unmodifiable([
         for (final client in clients)
           if (client.protocol == McpClientProtocol.modern)
             modernConnections
                     .where((c) => identical(c.client, client))
                     .firstOrNull ??
                 McpModernConnection.shared(client),
       ]);

  static const _log = SpringLog('spring.ai.mcp.client');

  /// The clients, in the order of their connections.
  final List<McpClient> clients;

  /// The 2026-07-28 connections, in the order of their clients.
  final List<McpModernConnection> modernConnections;

  /// Whether the connections of the revisions before 2026-07-28 are
  /// initialized at startup.
  final bool initializeAtStart;

  /// The client of the connection [name].
  McpClient operator [](String name) =>
      clients.where((client) => client.name == name).firstOrNull ??
      (throw ArgumentError.value(name, 'name', 'is no MCP connection'));

  @override
  Future<void> afterPropertiesSet() async {
    for (final client in clients) {
      if (client.transport case McpStreamableHttpClientTransport(listen: true)
          when client.protocol == McpClientProtocol.modern) {
        unawaited(
          client.initialize().catchError(
            (Object error) => _log.warning(
              "The MCP server '${client.name}' did not open its listen "
              'stream: $error',
            ),
          ),
        );
      }
    }
    if (!initializeAtStart) {
      return;
    }
    await Future.wait([
      for (final client in clients)
        if (client.protocol == McpClientProtocol.legacy)
          client.initialize().catchError(
            (Object error) => _log.warning(
              "The MCP server '${client.name}' did not initialize: $error",
            ),
          ),
    ]);
  }

  /// Closes the clients together: a server that does not take the end of
  /// its session (each waits `request-timeout` at most) holds up no other.
  @override
  Future<void> destroy() async {
    await Future.wait([for (final client in clients) client.close()]);
  }
}
