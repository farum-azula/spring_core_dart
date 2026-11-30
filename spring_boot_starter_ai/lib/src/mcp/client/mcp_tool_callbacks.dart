import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show DisposableBean, InitializingBean, SpringLog;
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_tool_utils.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback_provider.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_execution_exception.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// Which tools of the MCP servers of the revisions before 2026-07-28 a
/// chat model may call; a bean of it picks the tools of
/// `spring.ai.mcp.client.*` (an `McpModernToolFilter` picks those of the
/// 2026-07-28 connections).
///
/// Spring AI (Java): `McpToolFilter`.
abstract interface class McpToolFilter {
  /// The filter of [test].
  const factory McpToolFilter.of(
    bool Function(McpClient client, McpToolDefinition tool) test,
  ) = _FunctionToolFilter;

  /// Whether [client]'s [tool] is offered.
  bool accepts(McpClient client, McpToolDefinition tool);
}

final class _FunctionToolFilter implements McpToolFilter {
  const _FunctionToolFilter(this._test);

  final bool Function(McpClient client, McpToolDefinition tool) _test;

  @override
  bool accepts(McpClient client, McpToolDefinition tool) => _test(client, tool);
}

final class _AllTools implements McpToolFilter {
  const _AllTools();

  @override
  bool accepts(McpClient client, McpToolDefinition tool) => true;
}

/// The name a model sees for a tool of a server of the revisions before
/// 2026-07-28 (an `McpModernToolNamePrefixGenerator` names those of the
/// 2026-07-28 connections).
///
/// Spring AI (Java): `McpToolNamePrefixGenerator`.
abstract interface class McpToolNamePrefixGenerator {
  /// The tool's names as they are.
  ///
  /// Spring AI (Java): `McpToolNamePrefixGenerator.noPrefix()`.
  static const McpToolNamePrefixGenerator noPrefix = _NoPrefix();

  /// The name of [client]'s [tool].
  String prefixedToolName(McpClient client, McpToolDefinition tool);
}

final class _NoPrefix implements McpToolNamePrefixGenerator {
  const _NoPrefix();

  @override
  String prefixedToolName(McpClient client, McpToolDefinition tool) =>
      tool.name;
}

/// A tool's name made fit for every model (letters, digits, `_`), and
/// unique: a name taken by another server's tool becomes
/// `alt_<n>_<name>`.
///
/// Spring AI (Java): `DefaultMcpToolNamePrefixGenerator`.
final class DefaultMcpToolNamePrefixGenerator
    implements McpToolNamePrefixGenerator {
  static const _log = SpringLog('spring.ai.mcp.client');

  final _names = <(String, String), String>{};
  final _used = <String>{};
  var _counter = 1;

  @override
  String prefixedToolName(McpClient client, McpToolDefinition tool) =>
      _names[(client.name, tool.name)] ??= _unique(tool.name);

  String _unique(String name) {
    var unique = McpToolNames.format(name);
    if (!_used.add(unique)) {
      unique = 'alt_${_counter++}_$unique';
      _used.add(unique);
      _log.warning("Tool name '$name' already exists. Using '$unique'");
    }
    return unique;
  }
}

/// The names of MCP tools.
///
/// Spring AI (Java): `McpToolUtils.format` and `prefixedToolName`.
abstract final class McpToolNames {
  static final _invalid = RegExp(r'[^a-zA-Z0-9_\-\u3400-\u9fff\uf900-\ufaff]');

  /// [name] with only letters, digits, `_` (a `-` becomes `_`) and CJK
  /// ideographs.
  static String format(String name) =>
      name.replaceAll(_invalid, '').replaceAll('-', '_');

  /// [toolName] after [prefix] (each of its words' first letter:
  /// `my_books_server` is `m_b_s`) and [title], formatted, its last 64
  /// characters; an empty [prefix] or [toolName] is an [ArgumentError].
  static String prefixed(String prefix, String toolName, {String? title}) {
    if (prefix.isEmpty || toolName.isEmpty) {
      throw ArgumentError('Prefix or toolName cannot be null or empty');
    }
    final short = [
      for (final word in format(prefix).toLowerCase().split('_'))
        if (word.isNotEmpty) word[0],
    ].join('_');
    final name = [
      short,
      if (title != null && title.isNotEmpty) format(title),
      format(toolName),
    ].join('_');
    return name.length > 64 ? name.substring(name.length - 64) : name;
  }
}

/// A connection of the 2026-07-28 revision, as an `McpModernToolFilter`
/// and an `McpModernToolNamePrefixGenerator` see it: its [name] and the
/// [clientInfo] it sends. The revision has no handshake, so the server's
/// info is not here.
///
/// Spring AI (Java): `McpModernConnectionInfo`.
final class McpModernConnectionInfo {
  /// The connection [name] of [clientInfo].
  const McpModernConnectionInfo(this.name, this.clientInfo);

  /// The connection of [client].
  McpModernConnectionInfo.of(McpClient client)
    : this(client.name, client.clientInfo);

  /// The connection's name, as the application configured it.
  final String name;

  /// The name and version the client sends.
  final McpImplementation clientInfo;

  @override
  bool operator ==(Object other) =>
      other is McpModernConnectionInfo &&
      other.name == name &&
      other.clientInfo.name == clientInfo.name &&
      other.clientInfo.version == clientInfo.version;

  @override
  int get hashCode => Object.hash(name, clientInfo.name, clientInfo.version);
}

/// Which tools of the 2026-07-28 connections a chat model may call; a
/// bean of it picks them. An application with an [McpToolFilter] bean and
/// a 2026-07-28 connection needs one, or its startup fails: the legacy
/// filter does not filter them, and every tool would be offered.
///
/// Spring AI (Java): `McpModernToolFilter`.
abstract interface class McpModernToolFilter {
  /// The filter of [test].
  const factory McpModernToolFilter.of(
    bool Function(McpModernConnectionInfo connection, McpToolDefinition tool)
    test,
  ) = _FunctionModernToolFilter;

  /// The filter that offers every tool.
  ///
  /// Spring AI (Java): `McpModernToolFilter.acceptAll()`.
  static const McpModernToolFilter acceptAll = _AcceptAll();

  /// Whether [tool] of [connection] is offered.
  bool accepts(McpModernConnectionInfo connection, McpToolDefinition tool);
}

final class _AcceptAll implements McpModernToolFilter {
  const _AcceptAll();

  @override
  bool accepts(McpModernConnectionInfo connection, McpToolDefinition tool) =>
      true;
}

final class _FunctionModernToolFilter implements McpModernToolFilter {
  const _FunctionModernToolFilter(this._test);

  final bool Function(McpModernConnectionInfo, McpToolDefinition) _test;

  @override
  bool accepts(McpModernConnectionInfo connection, McpToolDefinition tool) =>
      _test(connection, tool);
}

/// The name a model sees for a tool of a 2026-07-28 connection; a bean of
/// it names them ([connectionPrefix] unless).
///
/// Spring AI (Java): `McpModernToolNamePrefixGenerator`.
abstract interface class McpModernToolNamePrefixGenerator {
  /// The generator of [name].
  const factory McpModernToolNamePrefixGenerator.of(
    String Function(McpModernConnectionInfo connection, McpToolDefinition tool)
    name,
  ) = _FunctionModernNames;

  /// The longest tool name most model providers take.
  static const maxToolNameLength = 64;

  /// `<connection>_<tool>`, formatted as [McpToolNames.format] does: the
  /// name depends only on the connection's name and the tool's, so a tool
  /// keeps it when its definition changes. A name over
  /// [maxToolNameLength] keeps its start (with the connection) and ends in
  /// `_` and eight hexadecimal digits of the two names (Java's
  /// `String.hashCode` of `<connection>\n<tool>`), so two long names stay
  /// apart.
  ///
  /// Spring AI (Java): `McpModernToolNamePrefixGenerator.connectionPrefix()`.
  static const McpModernToolNamePrefixGenerator connectionPrefix =
      _ConnectionPrefix();

  /// The tool's own name: tools of two connections with one name then
  /// collide, which the provider refuses.
  ///
  /// Spring AI (Java): `McpModernToolNamePrefixGenerator.noPrefix()`.
  static const McpModernToolNamePrefixGenerator noPrefix = _ModernNoPrefix();

  /// The name of [tool] of [connection].
  String prefixedToolName(
    McpModernConnectionInfo connection,
    McpToolDefinition tool,
  );
}

final class _ConnectionPrefix implements McpModernToolNamePrefixGenerator {
  const _ConnectionPrefix();

  @override
  String prefixedToolName(
    McpModernConnectionInfo connection,
    McpToolDefinition tool,
  ) {
    const max = McpModernToolNamePrefixGenerator.maxToolNameLength;
    final name =
        '${McpToolNames.format(connection.name)}_'
        '${McpToolNames.format(tool.name)}';
    if (name.length <= max) {
      return name;
    }
    final suffix = '_${_javaHashCode('${connection.name}\n${tool.name}')}';
    return '${name.substring(0, max - suffix.length)}$suffix';
  }

  // Java's String.hashCode (31 * h + UTF-16 unit, in 32 bits), as eight
  // hexadecimal digits.
  static String _javaHashCode(String text) {
    var hash = 0;
    for (final unit in text.codeUnits) {
      hash = (31 * hash + unit) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}

final class _ModernNoPrefix implements McpModernToolNamePrefixGenerator {
  const _ModernNoPrefix();

  @override
  String prefixedToolName(
    McpModernConnectionInfo connection,
    McpToolDefinition tool,
  ) => tool.name;
}

final class _FunctionModernNames implements McpModernToolNamePrefixGenerator {
  const _FunctionModernNames(this._name);

  final String Function(McpModernConnectionInfo, McpToolDefinition) _name;

  @override
  String prefixedToolName(
    McpModernConnectionInfo connection,
    McpToolDefinition tool,
  ) => _name(connection, tool);
}

/// What of a tool call's [ToolContext] goes to the MCP server, as the
/// request's `_meta`. Nothing by default ([noOp]): the context is the
/// application's (a user's id, a tenant, a token), and an MCP server is
/// often someone else's. A bean of it shares what it returns, for every
/// connection; the values it picks, or all of them with
/// [defaultConverter], Spring AI's default.
///
/// ```dart
/// // Declarative: a bean.
/// @Bean()
/// ToolContextToMcpMetaConverter mcpMeta() =>
///     ToolContextToMcpMetaConverter.of(
///       (context) => {'tenant': ?context.values['tenant']},
///     );
///
/// // Programmatic: the provider of a client of its own.
/// McpToolCallbackProvider(
///   [client],
///   metaConverter: ToolContextToMcpMetaConverter.defaultConverter,
/// );
/// ```
///
/// Spring AI (Java): `ToolContextToMcpMetaConverter` (whose default
/// auto-configuration sends every value: `defaultConverter()`).
abstract interface class ToolContextToMcpMetaConverter {
  /// The converter of [convert].
  const factory ToolContextToMcpMetaConverter.of(
    Map<String, Object?> Function(ToolContext context) convert,
  ) = _FunctionMetaConverter;

  /// Every value of the context but `null`s and the MCP server's own
  /// request (`McpToolUtils.exchangeKey`, a server's tool calling another
  /// server). A value is sent as JSON: one that is no JSON (and has no
  /// `toJson()`) fails the call, as Jackson does in Spring AI.
  ///
  /// Spring AI (Java): `ToolContextToMcpMetaConverter.defaultConverter()`.
  static const ToolContextToMcpMetaConverter defaultConverter =
      _DefaultMetaConverter();

  /// Nothing of the context.
  ///
  /// Spring AI (Java): `ToolContextToMcpMetaConverter.noOp()`.
  static const ToolContextToMcpMetaConverter noOp = _NoOpMetaConverter();

  /// The `_meta` entries of [context].
  Map<String, Object?> convert(ToolContext context);
}

final class _DefaultMetaConverter implements ToolContextToMcpMetaConverter {
  const _DefaultMetaConverter();

  @override
  Map<String, Object?> convert(ToolContext context) => {
    for (final MapEntry(:key, :value) in context.values.entries)
      if (key != McpToolUtils.exchangeKey && value != null) key: value,
  };
}

final class _NoOpMetaConverter implements ToolContextToMcpMetaConverter {
  const _NoOpMetaConverter();

  @override
  Map<String, Object?> convert(ToolContext context) => const {};
}

final class _FunctionMetaConverter implements ToolContextToMcpMetaConverter {
  const _FunctionMetaConverter(this._convert);

  final Map<String, Object?> Function(ToolContext context) _convert;

  @override
  Map<String, Object?> convert(ToolContext context) => _convert(context);
}

/// A tool of an MCP server of the revisions before 2026-07-28 as a tool
/// of the chat models: called with the model's arguments and the `_meta`
/// [metaConverter] makes of the call's tool context, its content back as
/// JSON (a result with no content but `structuredContent` gives that as
/// a text block, the backwards-compatible form MCP asks servers to send
/// with it); a result marked as an error is a [ToolExecutionException] (the
/// model sees it as the tool's failure: `Error calling tool: ...`), and so
/// is a protocol error or a result that is not of the schema (an
/// [McpError], which the model sees too).
///
/// Spring AI (Java): `AsyncMcpToolCallback`.
final class McpToolCallback implements ToolCallback {
  /// The tool [tool] of [client], named [name] for the model.
  McpToolCallback(
    this.client,
    this.tool, {
    String? name,
    this.metaConverter = ToolContextToMcpMetaConverter.noOp,
  }) : definition = _definition(name ?? tool.name, tool);

  /// The server's client.
  final McpClient client;

  /// The tool as the server lists it.
  final McpToolDefinition tool;

  /// What of the tool context goes to the server.
  final ToolContextToMcpMetaConverter metaConverter;

  @override
  final ToolDefinition definition;

  @override
  ToolMetadata get metadata => const ToolMetadata();

  @override
  Future<String> call(String arguments, [ToolContext? context]) async {
    final result = await _call(
      client,
      tool,
      definition,
      arguments,
      context == null ? null : metaConverter.convert(context),
    );
    return jsonEncode(_contentOf(result));
  }

  @override
  String toString() => 'McpToolCallback(${definition.name})';
}

/// A tool of a 2026-07-28 connection as a tool of the chat models: as
/// [McpToolCallback], but the `_meta` of the tool context leaves out the
/// keys the client sets itself (`progressToken` and those of
/// `io.modelcontextprotocol/`), and a result with `structuredContent` is
/// returned as `{"content": [...], "structuredContent": ...}`.
///
/// Spring AI (Java): `AsyncModernMcpToolCallback`.
final class McpModernToolCallback implements ToolCallback {
  /// The tool [tool] of [client], named [name] for the model.
  McpModernToolCallback(
    this.client,
    this.tool, {
    String? name,
    this.metaConverter = ToolContextToMcpMetaConverter.noOp,
  }) : definition = _definition(name ?? tool.name, tool);

  static const _reservedPrefix = 'io.modelcontextprotocol/';

  /// The connection's client.
  final McpClient client;

  /// The tool as the server lists it.
  final McpToolDefinition tool;

  /// What of the tool context goes to the server.
  final ToolContextToMcpMetaConverter metaConverter;

  @override
  final ToolDefinition definition;

  @override
  ToolMetadata get metadata => const ToolMetadata();

  @override
  Future<String> call(String arguments, [ToolContext? context]) async {
    final meta = context == null
        ? const <String, Object?>{}
        : {
            for (final MapEntry(:key, :value)
                in metaConverter.convert(context).entries)
              if (key != 'progressToken' && !key.startsWith(_reservedPrefix))
                key: value,
          };
    final result = await _call(client, tool, definition, arguments, meta);
    final content = [for (final c in result.content) c.toJson()];
    return jsonEncode(
      result.structuredContent == null
          ? content
          : {
              'content': content,
              'structuredContent': result.structuredContent,
            },
    );
  }

  @override
  String toString() => 'McpModernToolCallback(${definition.name})';
}

ToolDefinition _definition(String name, McpToolDefinition tool) =>
    ToolDefinition(
      name: name,
      description: tool.description ?? tool.title ?? tool.name,
      inputSchema: tool.inputSchema,
    );

Future<McpCallToolResult> _call(
  McpClient client,
  McpToolDefinition tool,
  ToolDefinition definition,
  String arguments,
  Map<String, Object?>? meta,
) async {
  final decoded = arguments.trim().isEmpty
      ? const <String, Object?>{}
      : jsonDecode(arguments);
  if (decoded is! Map) {
    throw FormatException(
      'The arguments of tool "${tool.name}" are not a JSON object',
      arguments,
    );
  }
  final McpCallToolResult result;
  try {
    result = await client.callTool(
      tool.name,
      decoded.cast<String, Object?>(),
      meta: meta,
    );
  } on McpError {
    rethrow;
  } on Object catch (error, stackTrace) {
    throw ToolExecutionException(definition, error, stackTrace);
  }
  if (result.isError) {
    // An Exception, not an Error: the model is told, as Spring AI's
    // IllegalStateException is a RuntimeException.
    throw ToolExecutionException(
      definition,
      Exception('Error calling tool: ${jsonEncode(_contentOf(result))}'),
    );
  }
  return result;
}

// The content blocks of [result] as JSON; with none, its structured
// content (when it has some) as a text block.
List<Map<String, Object?>> _contentOf(McpCallToolResult result) => [
  for (final block in result.content) block.toJson(),
  if (result.content.isEmpty && result.structuredContent != null)
    McpTextContent(jsonEncode(result.structuredContent)).toJson(),
];

// The tools of a few clients, listed ahead (a getter cannot wait): when
// started, again when a server says its tools changed, and, for a server
// that did not answer, after a cool-down.
final class _ToolListings {
  _ToolListings(this.clients, this.unreachableCoolDown, this._bind);

  static const _log = SpringLog('spring.ai.mcp.client');

  final List<McpClient> clients;
  final Duration unreachableCoolDown;
  final List<ToolCallback> Function(
    McpClient client,
    List<McpToolDefinition> tools,
  )
  _bind;

  final _tools = <McpClient, List<ToolCallback>>{};
  final _failedAt = <McpClient, DateTime>{};
  final _subscriptions = <StreamSubscription<McpJsonRpcNotification>>[];

  List<ToolCallback> get callbacks {
    final now = DateTime.now();
    for (final MapEntry(key: client, value: failedAt)
        in _failedAt.entries.toList()) {
      if (now.difference(failedAt) >= unreachableCoolDown) {
        _failedAt.remove(client);
        unawaited(_list(client));
      }
    }
    return [
      for (final client in clients) ...?_tools[client],
    ];
  }

  Future<void> start() async {
    for (final client in clients) {
      _subscriptions.add(
        client.notifications
            .where((n) => n.method == McpServer.toolsListChanged)
            .listen((_) => unawaited(_list(client))),
      );
    }
    await refresh();
  }

  Future<void> refresh() => Future.wait([for (final c in clients) _list(c)]);

  Future<void> _list(McpClient client) async {
    try {
      _tools[client] = List.unmodifiable(
        _bind(client, await client.listTools()),
      );
    } on Object catch (error) {
      _failedAt[client] = DateTime.now();
      _log.warning(
        "The MCP server '${client.name}' did not list its tools: $error",
      );
    }
  }

  Future<void> stop() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }
}

// Spring AI (Java): `ToolUtils.getDuplicateToolNames` and the providers'
// check of it.
List<ToolCallback> _unique(List<ToolCallback> callbacks) {
  final seen = <String>{};
  final duplicates = <String>{
    for (final callback in callbacks)
      if (!seen.add(callback.definition.name)) callback.definition.name,
  };
  if (duplicates.isNotEmpty) {
    throw StateError(
      'Multiple tools with the same name (${duplicates.join(', ')})',
    );
  }
  return callbacks;
}

/// The tools of the 2026-07-28 connections ([clients]) as tools of the
/// chat models: [filter] picks them, [names] names them
/// (`<connection>_<tool>` unless), each call's tool context goes as
/// [metaConverter] says. Two tools of one name are a [StateError].
///
/// Spring AI (Java): `AsyncModernMcpToolCallbackProvider` (which lists
/// the tools on each `getToolCallbacks()` unless the server lets a
/// public listing be kept; here, as for [McpToolCallbackProvider], they
/// are listed ahead and again when the server says they changed).
final class McpModernToolCallbackProvider
    implements ToolCallbackProvider, InitializingBean, DisposableBean {
  /// The tools of [clients].
  McpModernToolCallbackProvider(
    List<McpClient> clients, {
    this.filter = McpModernToolFilter.acceptAll,
    this.names = McpModernToolNamePrefixGenerator.connectionPrefix,
    this.metaConverter = ToolContextToMcpMetaConverter.noOp,
    Duration unreachableCoolDown = const Duration(seconds: 30),
  }) {
    _listings = _ToolListings(
      List.unmodifiable(clients),
      unreachableCoolDown,
      _bind,
    );
  }

  /// Which tools are offered.
  final McpModernToolFilter filter;

  /// How they are named.
  final McpModernToolNamePrefixGenerator names;

  /// What of a call's tool context goes to the server.
  final ToolContextToMcpMetaConverter metaConverter;

  late final _ToolListings _listings;

  /// The connections' clients.
  List<McpClient> get clients => _listings.clients;

  /// How long a server that did not answer is left before it is listed
  /// again.
  Duration get unreachableCoolDown => _listings.unreachableCoolDown;

  @override
  List<ToolCallback> get toolCallbacks => _unique(_listings.callbacks);

  /// Lists every server's tools and listens for their changes.
  @override
  Future<void> afterPropertiesSet() => _listings.start();

  /// Lists every server's tools again.
  Future<void> refresh() => _listings.refresh();

  @override
  Future<void> destroy() => _listings.stop();

  List<ToolCallback> _bind(McpClient client, List<McpToolDefinition> tools) {
    final connection = McpModernConnectionInfo.of(client);
    return [
      for (final tool in tools)
        if (filter.accepts(connection, tool))
          McpModernToolCallback(
            client,
            tool,
            name: names.prefixedToolName(connection, tool),
            metaConverter: metaConverter,
          ),
    ];
  }
}

/// The tools of MCP servers of the revisions before 2026-07-28
/// ([clients]), and those of [modern], as tools of the chat models, for
/// `ChatClient.tools(...)`: listed when the provider starts (a server
/// that does not answer is left out, and tried again after
/// [unreachableCoolDown]), again when a server says its tools changed;
/// [filter] picks them, [names] names them, each call's tool context goes
/// as [metaConverter] says. Two tools of one name are a [StateError].
///
/// ```dart
/// final answer = await chat.prompt('Find Dune').tools([mcpTools]).call();
/// ```
///
/// Spring AI (Java): `AsyncMcpToolCallbackProvider` (whose tools are
/// listed on the first `getToolCallbacks()`; a getter here cannot wait,
/// so they are listed ahead) with its `modernToolCallbackProvider`.
final class McpToolCallbackProvider
    implements ToolCallbackProvider, InitializingBean, DisposableBean {
  /// The tools of [clients] and of [modern].
  McpToolCallbackProvider(
    List<McpClient> clients, {
    McpToolFilter? filter,
    McpToolNamePrefixGenerator? names,
    this.metaConverter = ToolContextToMcpMetaConverter.noOp,
    this.modern,
    Duration unreachableCoolDown = const Duration(seconds: 30),
  }) : filter = filter ?? const _AllTools(),
       names = names ?? DefaultMcpToolNamePrefixGenerator() {
    _listings = _ToolListings(
      List.unmodifiable(clients),
      unreachableCoolDown,
      _bind,
    );
  }

  /// Which tools are offered.
  final McpToolFilter filter;

  /// How they are named.
  final McpToolNamePrefixGenerator names;

  /// What of a call's tool context goes to the server.
  final ToolContextToMcpMetaConverter metaConverter;

  /// The tools of the 2026-07-28 connections, or `null`.
  final McpModernToolCallbackProvider? modern;

  late final _ToolListings _listings;

  /// The servers' clients.
  List<McpClient> get clients => _listings.clients;

  /// How long a server that did not answer is left before it is listed
  /// again.
  Duration get unreachableCoolDown => _listings.unreachableCoolDown;

  @override
  List<ToolCallback> get toolCallbacks =>
      _unique([..._listings.callbacks, ...?modern?.toolCallbacks]);

  /// Lists every server's tools and listens for their changes.
  @override
  Future<void> afterPropertiesSet() async {
    await Future.wait([_listings.start(), ?modern?.afterPropertiesSet()]);
  }

  /// Lists every server's tools again.
  ///
  /// Spring AI (Java): `AsyncMcpToolCallbackProvider.invalidateCache()`.
  Future<void> refresh() async {
    await Future.wait([_listings.refresh(), ?modern?.refresh()]);
  }

  @override
  Future<void> destroy() async {
    await _listings.stop();
    await modern?.destroy();
  }

  List<ToolCallback> _bind(McpClient client, List<McpToolDefinition> tools) => [
    for (final tool in tools)
      if (filter.accepts(client, tool))
        McpToolCallback(
          client,
          tool,
          name: names.prefixedToolName(client, tool),
          metaConverter: metaConverter,
        ),
  ];
}
