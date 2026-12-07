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

/// A connection of the 2026-07-28 revision: its [client] (the
/// application's, outside any request: its listen stream, its list
/// changes, a direct use; with [McpClientScope.shared] the one of every
/// request too) and how the client of a request is made ([newClient]: a
/// new one each time, configured as every client of the connection is,
/// with its handlers and the application's customizers).
///
/// ```dart
/// McpModernToolCallbackProvider weatherTools(HttpTransport http) {
///   McpClient weather() => McpClient(
///     'weather',
///     McpStreamableHttpClientTransport(
///       Uri.parse('https://weather.example.com/mcp'),
///       http,
///       modern: true,
///     ),
///     clientInfo: const McpImplementation(name: 'forecast', version: '1.0.0'),
///     protocol: McpClientProtocol.modern,
///   );
///   final connection = McpModernConnection(weather(), newClient: weather);
///   return McpModernToolCallbackProvider([connection]);
/// }
/// ```
///
/// Spring AI (Java): `SyncModernMcpConnection` (`perRequest`, `shared`,
/// `scoped`, `applicationClient()`).
final class McpModernConnection {
  /// The connection of [client], the client of each request chosen as
  /// [scope] says among those [newClient] makes.
  McpModernConnection(
    this.client, {
    required McpClient Function() newClient,
    this.scope = McpClientScope.perRequest,
  }) : _factory = newClient {
    _builtFor[client] = this;
  }

  /// The connection of one client, [client], for every request
  /// ([McpClientScope.shared]).
  McpModernConnection.shared(this.client)
    : scope = McpClientScope.shared,
      _factory = null {
    _builtFor[client] = this;
  }

  // The connection each client was made for.
  static final _builtFor = Expando<McpModernConnection>('MCP connection');

  /// The application's client.
  final McpClient client;

  /// How many clients serve its requests.
  final McpClientScope scope;

  final McpClient Function()? _factory;

  /// Its name.
  String get name => client.name;

  /// As a filter, a name generator and a scope see it.
  McpModernConnectionInfo get info => McpModernConnectionInfo.of(client);

  /// A new client of the connection ([client] for a shared one).
  McpClient newClient() {
    final factory = _factory;
    if (factory == null) {
      return client;
    }
    final made = factory();
    _builtFor[made] = this;
    return made;
  }

  /// Whether [client] was made for this connection.
  bool owns(McpClient client) => identical(_builtFor[client], this);
}

/// Picks the client of each request of a connection with
/// `client-scope: custom`: one it keeps (one for each user, say, so that
/// a `private` listing is kept for that user as long as the server
/// allows) or a new one of `clientFactory`. A client of another
/// connection is a [StateError]. One bean serves every such connection:
/// key what it keeps by the connection's name too.
///
/// ```dart
/// /// The user of the current request (the application's own bean).
/// abstract interface class CurrentUser {
///   String get name;
/// }
///
/// @Configuration()
/// class McpScopes {
///   @Bean()
///   McpModernClientScope perUser(CurrentUser user) {
///     final clients = <String, McpClient>{};
///     return McpModernClientScope.of(
///       (connection, clientFactory) => clients.putIfAbsent(
///         '${connection.name}/${user.name}',
///         clientFactory,
///       ),
///     );
///   }
/// }
/// ```
///
/// Spring AI (Java): `SyncModernMcpClientScope`.
abstract interface class McpModernClientScope {
  /// The scope of [client].
  const factory McpModernClientScope.of(
    McpClient Function(
      McpModernConnectionInfo connection,
      McpClient Function() clientFactory,
    )
    client,
  ) = _FunctionClientScope;

  /// The client of the current request of [connection]: a kept one, or a
  /// new one of [clientFactory].
  McpClient client(
    McpModernConnectionInfo connection,
    McpClient Function() clientFactory,
  );
}

final class _FunctionClientScope implements McpModernClientScope {
  const _FunctionClientScope(this._client);

  final McpClient Function(McpModernConnectionInfo, McpClient Function())
  _client;

  @override
  McpClient client(
    McpModernConnectionInfo connection,
    McpClient Function() clientFactory,
  ) => _client(connection, clientFactory);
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
/// // Declarative: a bean, for every auto-configured connection.
/// @Configuration()
/// class McpMeta {
///   @Bean()
///   ToolContextToMcpMetaConverter mcpMeta() =>
///       ToolContextToMcpMetaConverter.of(
///         (context) => {'tenant': ?context.values['tenant']},
///       );
/// }
///
/// // Programmatic: the provider of a client of its own.
/// McpToolCallbackProvider bookTools(McpClient books) =>
///     McpToolCallbackProvider(
///       [books],
///       metaConverter: ToolContextToMcpMetaConverter.defaultConverter,
///     );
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
/// model sees it as the tool's failure: `Error calling tool: ` and the
/// result's content as JSON), and so is a server that cannot be reached
/// or does not answer in time; a protocol error or a result that is not
/// of the schema is thrown as the [McpError] it is (which the model sees
/// too).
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

// A tool listing kept: its tools until [expiresAt], while the listings
// of its connection are of [generation].
final class _KeptListing {
  _KeptListing(this.tools, this.expiresAt, this.generation);

  final List<McpToolDefinition> tools;
  final DateTime expiresAt;
  final int generation;
}

/// The tools of the 2026-07-28 connections ([connections]) as tools of the
/// chat models, resolved for each request ([resolveToolCallbacks], which
/// `ChatClient` calls when a request runs): the client of the request is
/// the connection's scope's ([McpClientScope]: a new one, the shared one,
/// or the one [clientScope] picks), its tools listed through it unless a
/// listing may be kept. A listing the server marks `public` with a
/// `ttlMs` is kept for every request for that time; one it marks
/// `private` is kept by the client that listed it (so by a shared client,
/// or one a custom scope keeps, never across the requests of
/// `per-request`); a `ttlMs` of zero is listed again each time. When the
/// application's client of a connection hears that its tools changed (a
/// connection that listens), every kept listing of the connection is
/// dropped. A server that does not answer is left out and asked again
/// after [unreachableCoolDown].
///
/// [filter] picks the tools, [names] names them (`<connection>_<tool>`
/// unless), each call's tool context goes as [metaConverter] says, and
/// each call goes through the client of its request (its input-required
/// rounds answered by that client's handlers). Two tools of one name are
/// a [StateError].
///
/// Spring AI (Java): `AsyncModernMcpToolCallbackProvider` and
/// `SyncModernMcpToolCallbackProvider` with their connections' client
/// scopes.
final class McpModernToolCallbackProvider
    implements AsyncToolCallbackProvider, InitializingBean, DisposableBean {
  /// The tools of [connections].
  McpModernToolCallbackProvider(
    List<McpModernConnection> connections, {
    this.filter = McpModernToolFilter.acceptAll,
    this.names = McpModernToolNamePrefixGenerator.connectionPrefix,
    this.metaConverter = ToolContextToMcpMetaConverter.noOp,
    this.unreachableCoolDown = const Duration(seconds: 30),
    this.clientScope,
  }) : connections = List.unmodifiable(connections) {
    for (final connection in connections) {
      if (connection.scope == McpClientScope.custom && clientScope == null) {
        throw StateError(
          "The MCP connection '${connection.name}' sets client-scope=custom, "
          'but no McpModernClientScope bean is defined to select its '
          'clients.',
        );
      }
    }
  }

  static const _log = SpringLog('spring.ai.mcp.client');

  /// The connections.
  final List<McpModernConnection> connections;

  /// Which tools are offered.
  final McpModernToolFilter filter;

  /// How they are named.
  final McpModernToolNamePrefixGenerator names;

  /// What of a call's tool context goes to the server.
  final ToolContextToMcpMetaConverter metaConverter;

  /// How long a server that did not answer is left before it is listed
  /// again.
  final Duration unreachableCoolDown;

  /// Picks the clients of the connections of [McpClientScope.custom].
  final McpModernClientScope? clientScope;

  final _generations = <McpModernConnection, int>{};
  final _publicListings = <McpModernConnection, _KeptListing>{};
  final _clientListings = Expando<_KeptListing>('MCP tool listing');
  final _failedAt = <McpModernConnection, DateTime>{};
  final _privateNoted = <McpModernConnection>{};
  final _subscriptions = <StreamSubscription<McpJsonRpcNotification>>[];

  /// The connections' application clients.
  List<McpClient> get clients => [
    for (final connection in connections) connection.client,
  ];

  /// The tools of a request: each connection's, listed through the client
  /// of the request unless a listing may be kept.
  @override
  Future<List<ToolCallback>> resolveToolCallbacks() async {
    final tools = await Future.wait([
      for (final connection in connections) _resolve(connection),
    ]);
    return _unique([for (final some in tools) ...some]);
  }

  /// The tools known without waiting: those of a listing kept for every
  /// request, or by a shared client; a connection without one gives none
  /// (give the provider to `ChatClientRequestSpec.tools`, which resolves
  /// it).
  @override
  List<ToolCallback> get toolCallbacks => _unique([
    for (final connection in connections)
      if (_keptFor(connection, null) case final kept?)
        ..._bind(connection, _clientOf(connection), kept.tools),
  ]);

  /// Listens for the changes of each connection's tools, as its
  /// application client hears them.
  @override
  Future<void> afterPropertiesSet() async {
    for (final connection in connections) {
      _subscriptions.add(
        connection.client.notifications
            .where((n) => n.method == McpServer.toolsListChanged)
            .listen((_) => _drop(connection)),
      );
    }
  }

  /// Drops every kept listing: the next request lists again.
  Future<void> refresh() async {
    connections.forEach(_drop);
  }

  @override
  Future<void> destroy() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }

  void _drop(McpModernConnection connection) {
    _generations[connection] = (_generations[connection] ?? 0) + 1;
    _publicListings.remove(connection);
  }

  Future<List<ToolCallback>> _resolve(McpModernConnection connection) async {
    if (_failedAt[connection] case final failedAt?) {
      if (DateTime.now().difference(failedAt) < unreachableCoolDown) {
        return const [];
      }
      _failedAt.remove(connection);
    }
    final client = _clientOf(connection);
    final kept = _keptFor(connection, client);
    if (kept != null) {
      return _bind(connection, client, kept.tools);
    }
    final generation = _generations[connection] ?? 0;
    final McpToolListing listing;
    try {
      listing = await client.listToolListing();
    } on Object catch (error) {
      _failedAt[connection] = DateTime.now();
      _log.warning(
        "The MCP server '${connection.name}' did not list its tools: $error",
      );
      return const [];
    }
    if (listing.ttl > Duration.zero &&
        generation == (_generations[connection] ?? 0)) {
      final keep = _KeptListing(
        listing.tools,
        DateTime.now().add(listing.ttl),
        generation,
      );
      if (listing.cacheScope == McpCacheScope.public) {
        _publicListings[connection] = keep;
      } else {
        _clientListings[client] = keep;
        if (connection.scope == McpClientScope.perRequest &&
            _privateNoted.add(connection)) {
          _log.info(
            "The MCP server '${connection.name}' lets its private tool "
            'listing be kept, which a per-request client does not keep: set '
            'client-scope: shared for a server called under one identity, '
            'or custom to keep a client for each user',
          );
        }
      }
    }
    return _bind(connection, client, listing.tools);
  }

  // The listing of [connection] that may be used without asking: the one
  // kept for every request, else the one [client] keeps (the shared
  // client's when [client] is null and the connection is shared).
  _KeptListing? _keptFor(McpModernConnection connection, McpClient? client) {
    final generation = _generations[connection] ?? 0;
    final now = DateTime.now();
    bool fresh(_KeptListing? kept) =>
        kept != null &&
        kept.generation == generation &&
        kept.expiresAt.isAfter(now);
    final public = _publicListings[connection];
    if (fresh(public)) {
      return public;
    }
    final own = switch (client) {
      final client? => _clientListings[client],
      null when connection.scope == McpClientScope.shared =>
        _clientListings[connection.client],
      null => null,
    };
    return fresh(own) ? own : null;
  }

  // The client of the current request of [connection], as its scope says.
  McpClient _clientOf(McpModernConnection connection) {
    switch (connection.scope) {
      case McpClientScope.shared:
        return connection.client;
      case McpClientScope.perRequest:
        return connection.newClient();
      case McpClientScope.custom:
        final client = clientScope!.client(
          connection.info,
          connection.newClient,
        );
        if (!connection.owns(client)) {
          throw StateError(
            'The McpModernClientScope returned a client of the MCP connection '
            "'${client.name}' for the connection '${connection.name}': it "
            'must return a client its clientFactory made',
          );
        }
        return client;
    }
  }

  List<ToolCallback> _bind(
    McpModernConnection connection,
    McpClient client,
    List<McpToolDefinition> tools,
  ) {
    final info = connection.info;
    return [
      for (final tool in tools)
        if (filter.accepts(info, tool))
          McpModernToolCallback(
            client,
            tool,
            name: names.prefixedToolName(info, tool),
            metaConverter: metaConverter,
          ),
    ];
  }
}

/// The tools of MCP servers of the revisions before 2026-07-28
/// ([clients]), and those of [modern], as tools of the chat models, for
/// `ChatClientRequestSpec.tools`: the legacy servers' listed when the provider
/// starts (a server that does not answer is left out, and tried again
/// after [unreachableCoolDown]), again when a server says its tools
/// changed; the 2026-07-28 connections' resolved for each request
/// ([resolveToolCallbacks], which `ChatClient` calls when the request
/// runs). [filter] picks them, [names] names them, each call's tool
/// context goes as [metaConverter] says. Two tools of one name are a
/// [StateError].
///
/// ```dart
/// Future<String?> ask(ChatClient chat, McpToolCallbackProvider tools) =>
///     chat
///         .prompt('Which novels by Jane Austen does the library have?')
///         .tools([tools])
///         .call()
///         .content();
/// ```
///
/// Spring AI (Java): `AsyncMcpToolCallbackProvider` (whose tools are
/// listed on the first `getToolCallbacks()`; a getter here cannot wait,
/// so the legacy servers' are listed ahead) with its
/// `modernToolCallbackProvider`.
final class McpToolCallbackProvider
    implements AsyncToolCallbackProvider, InitializingBean, DisposableBean {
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

  /// The tools of the legacy servers, and those of the 2026-07-28
  /// connections known without waiting.
  @override
  List<ToolCallback> get toolCallbacks =>
      _unique([..._listings.callbacks, ...?modern?.toolCallbacks]);

  /// The tools of a request: the legacy servers' and those of the
  /// 2026-07-28 connections, resolved for it.
  @override
  Future<List<ToolCallback>> resolveToolCallbacks() async => _unique([
    ..._listings.callbacks,
    ...?await modern?.resolveToolCallbacks(),
  ]);

  /// Lists every legacy server's tools and listens for their changes (and
  /// for the changes of the 2026-07-28 connections' tools).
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
