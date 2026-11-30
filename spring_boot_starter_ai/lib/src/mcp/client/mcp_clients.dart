import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show DisposableBean, InitializingBean, SpringLog;
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client.dart';

/// The application's MCP clients, one per connection of
/// `spring.ai.mcp.client.*`: those of the revisions before 2026-07-28
/// initialized at startup (with [initializeAtStart]; a server that does
/// not answer is logged and initialized on its first request), those of
/// 2026-07-28 on their first request (it has no handshake), all closed
/// together with the application.
///
/// Spring AI (Java): the `mcpAsyncClients` list bean of
/// `McpClientAutoConfiguration`.
final class McpClients implements InitializingBean, DisposableBean {
  /// The clients [clients].
  McpClients(List<McpClient> clients, {this.initializeAtStart = true})
    : clients = List.unmodifiable(clients);

  static const _log = SpringLog('spring.ai.mcp.client');

  /// The clients, in the order of their connections.
  final List<McpClient> clients;

  /// Whether the connections of the revisions before 2026-07-28 are
  /// initialized at startup.
  final bool initializeAtStart;

  /// The client of the connection [name].
  McpClient operator [](String name) =>
      clients.where((client) => client.name == name).firstOrNull ??
      (throw ArgumentError.value(name, 'name', 'is no MCP connection'));

  @override
  Future<void> afterPropertiesSet() async {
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
