import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';

/// The stdio transport of an MCP server: one client, which started the
/// server's process, sends a JSON-RPC message per line on `input` and
/// reads the answers, one per line, on `output` (the process's stdin and
/// stdout; logs go to stderr). Requests are answered as they come, a long
/// tool call does not hold the others; the server's list changes reach
/// the client once it is initialized.
///
/// ```dart
/// import 'dart:io';
///
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
///
/// Future<void> serveOverStdio(McpServer server) =>
///     McpStdioServerTransport(server, input: stdin, output: stdout).serve();
/// ```
///
/// Spring AI (Java): the MCP Java SDK's
/// `StdioServerTransportProvider` (`spring.ai.mcp.server.stdio: true`).
final class McpStdioServerTransport {
  /// The transport of [server] on `input` and `output`.
  McpStdioServerTransport(
    this.server, {
    required this._input,
    required this._output,
  });

  /// The session's id.
  static const sessionId = 'stdio';

  /// The server it serves.
  final McpServer server;

  final Stream<List<int>> _input;
  final StreamSink<List<int>> _output;

  /// The one client's session.
  final session = McpServerSession(sessionId);

  /// Answers `input` until it ends, then waits for the requests still
  /// running.
  Future<void> serve() async {
    final running = <Future<void>>{};
    final changes = server.changes.listen((notification) {
      if (session.initialized && session.wants(notification)) {
        _send(notification);
      }
    });
    try {
      await for (final line
          in _input.transform(utf8.decoder).transform(const LineSplitter())) {
        if (line.trim().isEmpty) {
          continue;
        }
        final message = _read(line);
        if (message == null) {
          continue;
        }
        late final Future<void> answer;
        answer = _answer(message).whenComplete(() => running.remove(answer));
        running.add(answer);
      }
      session.close();
      await Future.wait(running);
    } finally {
      await changes.cancel();
    }
  }

  McpJsonRpcMessage? _read(String line) {
    try {
      return McpJsonRpcMessage.fromJson(jsonDecode(line));
    } on FormatException {
      _send(
        const McpJsonRpcErrorResponse(
          null,
          McpError(McpError.parseError, 'Parse error'),
        ),
      );
    } on McpError catch (error) {
      _send(McpJsonRpcErrorResponse(null, error));
    }
    return null;
  }

  Future<void> _answer(McpJsonRpcMessage message) async {
    final answer = await server.handle(
      message,
      session: session,
      notify: _send,
    );
    if (answer != null) {
      _send(answer);
    }
  }

  void _send(McpJsonRpcMessage message) =>
      _output.add(utf8.encode('${jsonEncode(message.toJson())}\n'));
}
