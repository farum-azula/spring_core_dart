import 'dart:async';
import 'dart:io' as io;

/// A started server process: its stdin, stdout and stderr, and a way to
/// end it.
typedef McpProcess = ({
  StreamSink<List<int>> stdin,
  Stream<List<int>> stdout,
  Stream<List<int>> stderr,
  void Function() kill,
});

/// Starts [command] with [arguments] and exactly [environment]: nothing
/// of the application's own environment is passed on unless it is in
/// [environment].
Future<McpProcess> startMcpProcess(
  String command,
  List<String> arguments,
  Map<String, String> environment,
) async {
  final process = await io.Process.start(
    command,
    arguments,
    environment: environment,
    includeParentEnvironment: false,
  );
  return (
    stdin: process.stdin,
    stdout: process.stdout,
    stderr: process.stderr,
    kill: () => process.kill(),
  );
}

/// The application's environment variables, and whether it runs on
/// Windows.
({Map<String, String> variables, bool windows}) mcpParentEnvironment() =>
    (variables: io.Platform.environment, windows: io.Platform.isWindows);
