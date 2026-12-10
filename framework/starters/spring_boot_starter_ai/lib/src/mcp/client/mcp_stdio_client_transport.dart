import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_message_limits.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_process.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';

/// The stdio transport of an MCP client: it starts the server's process
/// ([command] with [arguments]) and talks to it a JSON-RPC message per
/// line on its stdin and stdout; what the server writes on stderr goes to
/// [onStderr].
///
/// The process gets only a few variables of the application's
/// environment ([inheritedVariables], or [inheritedWindowsVariables] on
/// Windows: what a shell and a package runner need), and [environment]
/// over them, as the MCP SDKs for TypeScript and Python do; with
/// [inheritEnvironment] it gets all of it (Spring AI's default), API keys
/// and other secrets of the application included.
///
/// A variable the server needs beyond those (a display, `DISPLAY` or
/// `WAYLAND_DISPLAY`, for a server that opens windows; a proxy,
/// `HTTPS_PROXY`, `HTTP_PROXY`, `NO_PROXY`; the certificates of a
/// company's TLS inspection, `NODE_EXTRA_CA_CERTS`, `SSL_CERT_FILE`,
/// `REQUESTS_CA_BUNDLE`) goes in [environment].
///
/// Whatever the server writes cannot fail the application: bytes that are
/// not UTF-8 are replaced, a line that is no JSON-RPC message goes to
/// [onStderr], a line longer than [maxMessageSize] bytes is skipped. A
/// request that times out is forgotten (its late answer dropped). Once
/// the process ends (its stdout closes, its stdin breaks) or the
/// transport is closed every request waiting fails, and every later one
/// fails at once; the process is not started again (Spring AI's neither):
/// a new client starts it.
///
/// On Windows a command such as `npx` is a `.cmd` script that a process
/// is not started from directly: run it through the shell, as in
/// `McpStdioClientTransport('cmd.exe', arguments: ['/c', 'npx', '-y',
/// 'notes-mcp-server'])`.
///
/// Spring AI (Java): the MCP Java SDK's `StdioClientTransport`
/// (`spring.ai.mcp.client.stdio.connections.*`).
final class McpStdioClientTransport implements McpClientTransport {
  /// The transport of the server [command].
  McpStdioClientTransport(
    this.command, {
    this.arguments = const [],
    this.environment = const {},
    this.inheritEnvironment = false,
    this.maxMessageSize = defaultMcpMaxMessageSize,
    this.onStderr,
    Future<McpProcess> Function(String, List<String>, Map<String, String>)?
    start,
  }) : _start = start ?? startMcpProcess;

  /// The variables of the application's environment a server process
  /// gets on Linux and macOS (the MCP TypeScript SDK's, with `TMPDIR`).
  static const inheritedVariables = [
    'HOME',
    'LOGNAME',
    'PATH',
    'SHELL',
    'TERM',
    'TMPDIR',
    'USER',
  ];

  /// The variables of the application's environment a server process
  /// gets on Windows (the MCP TypeScript SDK's, with `PATHEXT`,
  /// `PROGRAMFILES` and `COMSPEC`, which `cmd.exe` and `npx` need).
  static const inheritedWindowsVariables = [
    'APPDATA',
    'COMSPEC',
    'HOMEDRIVE',
    'HOMEPATH',
    'LOCALAPPDATA',
    'PATH',
    'PATHEXT',
    'PROCESSOR_ARCHITECTURE',
    'PROGRAMFILES',
    'SYSTEMDRIVE',
    'SYSTEMROOT',
    'TEMP',
    'USERNAME',
    'USERPROFILE',
  ];

  static const _log = SpringLog('spring.ai.mcp.client');

  /// The server's executable.
  final String command;

  /// Its arguments.
  final List<String> arguments;

  /// Its own environment variables, over those it inherits.
  final Map<String, String> environment;

  /// Whether the process gets the whole environment of the application
  /// instead of [inheritedVariables].
  final bool inheritEnvironment;

  /// The longest line read from the server, in bytes.
  final int maxMessageSize;

  /// Gets each line the server writes on stderr, or `null` to drop them.
  final void Function(String line)? onStderr;

  final Future<McpProcess> Function(String, List<String>, Map<String, String>)
  _start;

  McpProcess? _process;
  var _ended = false;
  var _closed = false;
  void Function(McpJsonRpcMessage message)? _onMessage;
  final _pending = <Object, Completer<McpJsonRpcMessage>>{};

  /// The environment of a server process: [configured] over the variables
  /// of [parent] (the application's environment) that a process inherits,
  /// [inheritedVariables] or, when [windows], [inheritedWindowsVariables];
  /// all of [parent] with [inherit]. A value that starts with `()` (a
  /// shell function) is not inherited.
  static Map<String, String> environmentOf(
    Map<String, String> configured, {
    required Map<String, String> parent,
    bool inherit = false,
    bool windows = false,
  }) => {
    if (inherit)
      ...parent
    else
      for (final name
          in windows ? inheritedWindowsVariables : inheritedVariables)
        if (parent[name] case final value? when !value.startsWith('()'))
          name: value,
    ...configured,
  };

  @override
  Future<void> start(void Function(McpJsonRpcMessage message) onMessage) async {
    _onMessage = onMessage;
    final parent = mcpParentEnvironment();
    final process = _process = await _start(
      command,
      arguments,
      environmentOf(
        environment,
        parent: parent.variables,
        inherit: inheritEnvironment,
        windows: parent.windows,
      ),
    );
    _ended = false;
    _closed = false;
    unawaited(
      process.stdin.done.then<void>(
        (_) {},
        onError: (Object error) => _end(process, 'its stdin failed: $error'),
      ),
    );
    process.stdout
        .transform(
          McpLineSplitter(
            maxMessageSize,
            onTooLong: (length) => _log.warning(
              "The MCP server '$command' wrote a line of $length bytes, "
              'over spring.ai.mcp.client.max-message-size ($maxMessageSize): '
              'skipped',
            ),
            onMalformed: _receivedMalformed,
          ),
        )
        .listen(
          _received,
          onError: (Object error) => _log.warning(
            "The MCP server '$command' could not be read: $error",
          ),
          onDone: () => _end(process, 'it ended'),
        );
    process.stderr.transform(McpLineSplitter(maxMessageSize)).listen(
      (line) {
        try {
          onStderr?.call(line);
        } on Object catch (error) {
          _log.warning(
            "A line of the MCP server '$command' on stderr was not "
            'handled: $error',
          );
        }
      },
      onError: (Object error) => _log.warning(
        "The stderr of the MCP server '$command' could not be read: "
        '$error',
      ),
    );
  }

  void _received(String line) {
    if (line.trim().isEmpty) {
      return;
    }
    try {
      final McpJsonRpcMessage message;
      try {
        message = McpJsonRpcMessage.fromJson(jsonDecode(line));
      } on FormatException {
        onStderr?.call(line);
        return;
      } on McpError {
        onStderr?.call(line);
        return;
      }
      switch (message) {
        case McpJsonRpcResponse(:final id) ||
                McpJsonRpcErrorResponse(:final Object id)
            when _pending.containsKey(id):
          _pending.remove(id)!.complete(message);
        default:
          _onMessage?.call(message);
      }
    } on Object catch (error) {
      _log.warning(
        "A message of the MCP server '$command' was not handled: $error",
      );
    }
  }

  // A line of stdout that is not valid UTF-8 is no message: the request it
  // answers, when its id can be read, fails, where the answer with its
  // bytes replaced handed on a result that is not the server's; any other
  // such line is noise, for onStderr as text for people.
  void _receivedMalformed(String text, int length, FormatException error) {
    Object? answered;
    try {
      if (jsonDecode(text) case final Map<String, Object?> map
          when !map.containsKey('method')) {
        answered = map['id'];
      }
    } on FormatException {
      answered = null;
    }
    try {
      if (answered != null && _pending.containsKey(answered)) {
        _pending
            .remove(answered)!
            .completeError(
              McpError(
                McpError.parseError,
                "The answer of the MCP server '$command' to request "
                '$answered is not valid UTF-8 ($length bytes): '
                '${error.message}',
              ),
            );
        return;
      }
      onStderr?.call(text);
    } on Object catch (failure) {
      _log.warning(
        "A message of the MCP server '$command' was not handled: $failure",
      );
    }
  }

  // The process ended or can no longer be written to: the requests
  // waiting fail, and so does every later one.
  void _end(McpProcess process, String why) {
    if (!identical(_process, process)) {
      return;
    }
    _process = null;
    _ended = true;
    _log.warning("The MCP server '$command' is gone: $why");
    final failure = _endedError();
    for (final pending in _pending.values) {
      pending.completeError(failure);
    }
    _pending.clear();
    try {
      process.kill();
    } on Object {
      // It is gone already.
    }
  }

  McpError _endedError() => McpError(
    McpError.internalError,
    _closed
        ? "The stdio transport of the MCP server '$command' is closed"
        : "The MCP server process '$command' ended",
  );

  @override
  Future<McpJsonRpcMessage> request(
    McpJsonRpcRequest request, {
    Duration? timeout,
  }) {
    final answer = Completer<McpJsonRpcMessage>();
    _pending[request.id] = answer;
    try {
      _write(request);
    } on Object catch (error, stackTrace) {
      _pending.remove(request.id);
      return Future.error(error, stackTrace);
    }
    if (timeout == null) {
      return answer.future;
    }
    return answer.future.timeout(
      timeout,
      onTimeout: () {
        if (identical(_pending[request.id], answer)) {
          _pending.remove(request.id);
        }
        throw TimeoutException(
          "The MCP server '$command' did not answer ${request.method}",
          timeout,
        );
      },
    );
  }

  /// Writes [message] on the server's stdin, where it is queued at once:
  /// there is nothing to wait for, [timeout] or not.
  @override
  Future<void> send(McpJsonRpcMessage message, {Duration? timeout}) async =>
      _write(message);

  void _write(McpJsonRpcMessage message) {
    final process = _process;
    if (process == null) {
      if (_ended) {
        throw _endedError();
      }
      throw StateError('The stdio transport is not started');
    }
    try {
      process.stdin.add(utf8.encode('${jsonEncode(message.toJson())}\n'));
    } on Object catch (error) {
      _end(process, 'its stdin failed: $error');
      throw _endedError();
    }
  }

  /// Closes the server's stdin, waits a moment ([stdinWait], or [timeout]
  /// when it is shorter) for it to take what is queued, and ends the
  /// process: a server that does not read its stdin cannot hold close up.
  @override
  Future<void> close({Duration? timeout}) async {
    final process = _process;
    _process = null;
    if (process != null) {
      _closed = true;
      _ended = true;
    }
    final failure = _endedError();
    for (final pending in _pending.values) {
      pending.completeError(failure);
    }
    _pending.clear();
    if (process != null) {
      final wait = timeout != null && timeout < stdinWait ? timeout : stdinWait;
      try {
        await process.stdin.close().timeout(wait);
      } on Object {
        // Not taken in time, or a broken pipe: the process is ended anyway.
      }
      process.kill();
    }
  }

  /// How long [close] waits at most for the server's stdin to take what
  /// is queued before it ends the process.
  static const stdinWait = Duration(milliseconds: 500);
}
