import 'dart:async';

/// A started server process: its stdin, stdout and stderr, and a way to
/// end it.
typedef McpProcess = ({
  StreamSink<List<int>> stdin,
  Stream<List<int>> stdout,
  Stream<List<int>> stderr,
  void Function() kill,
});

/// Starts [command]; this platform has no processes.
Future<McpProcess> startMcpProcess(
  String command,
  List<String> arguments,
  Map<String, String> environment,
) => throw UnsupportedError(
  'MCP over stdio starts a process, which needs dart:io',
);

/// The application's environment variables: none on this platform.
({Map<String, String> variables, bool windows}) mcpParentEnvironment() =>
    (variables: const {}, windows: false);
