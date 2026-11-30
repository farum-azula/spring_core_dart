import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_stdio_server_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp_server_stdio/process_streams.dart';

/// Serves the MCP server on the process's stdin and stdout once the
/// application has started (`spring.ai.mcp.server.stdio: true`).
///
/// The protocol has stdout to itself, so the start fails unless the logs
/// go to stderr (`logging.console.target: stderr`) and no banner is
/// printed (`spring.main.banner-mode: off` or `log`).
///
/// Spring AI (Java): `StdioServerTransportProvider` in
/// `McpServerAutoConfiguration`.
@Component()
@ConditionalOnProperty.names([
  'spring.ai.mcp.server.enabled',
  'spring.ai.mcp.server.stdio',
], havingValue: 'true')
final class McpStdioServerLifecycle with SmartLifecycle {
  /// The lifecycle of [server], checked against [environment].
  McpStdioServerLifecycle(this.server, this.environment);

  /// The server it serves.
  final McpServer server;

  /// Where the logging and banner settings are read.
  final Environment environment;

  var _running = false;

  @override
  bool get isRunning => _running;

  @override
  void start() {
    final target = environment.getProperty('logging.console.target');
    final banner = environment.getProperty('spring.main.banner-mode');
    if (target?.toLowerCase() != 'stderr' ||
        !const {'off', 'false', 'log'}.contains(banner?.toLowerCase())) {
      throw StateError(
        'MCP over stdio writes its messages on stdout, so nothing else may: '
        'set logging.console.target: stderr and spring.main.banner-mode: '
        'off',
      );
    }
    _running = true;
    unawaited(
      McpStdioServerTransport(
        server,
        input: processInput,
        output: processOutput,
      ).serve().whenComplete(() => _running = false),
    );
  }

  @override
  void stop() => _running = false;
}
