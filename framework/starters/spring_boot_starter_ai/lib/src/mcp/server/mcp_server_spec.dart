import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_request_state.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_features.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_execution_exception.dart';

/// What an [McpServer] is made of, before it is made: the values of
/// `spring.ai.mcp.server.*` and the specification beans, which the
/// application's [McpServerCustomizer] beans change.
///
/// ```dart
/// @Component()
/// class RootsLog implements McpServerCustomizer {
///   @override
///   void customize(McpServerSpec spec) => spec.rootsChangeHandlers.add(
///     (context, roots) => print('${context.clientInfo?.name}: $roots'),
///   );
/// }
/// ```
///
/// Spring AI (Java): the MCP Java SDK's `McpServer.AsyncSpecification`.
final class McpServerSpec {
  /// The server [serverInfo].
  McpServerSpec(this.serverInfo);

  /// Who the server is.
  McpImplementation serverInfo;

  /// How a client should use the server, or `null`.
  String? instructions;

  /// The tools.
  final List<McpToolSpecification> tools = [];

  /// The resources.
  final List<McpResourceSpecification> resources = [];

  /// The resource templates.
  final List<McpResourceTemplateSpecification> resourceTemplates = [];

  /// The prompts.
  final List<McpPromptSpecification> prompts = [];

  /// The completions.
  final List<McpCompletionSpecification> completions = [];

  /// Whether the server offers tools.
  bool toolCapability = true;

  /// Whether the server offers resources.
  bool resourceCapability = true;

  /// Whether the server offers prompts.
  bool promptCapability = true;

  /// Whether the server completes arguments.
  bool completionCapability = true;

  /// Whether a change of the tools is notified.
  bool toolChangeNotification = true;

  /// Whether a change of the resources is notified.
  bool resourceChangeNotification = true;

  /// Whether a change of the prompts is notified.
  bool promptChangeNotification = true;

  /// Whether a client may subscribe to a resource's changes.
  bool resourceSubscribe = false;

  /// The most resources a session subscribes to, and a
  /// `subscriptions/listen` stream names.
  int maxResourceSubscriptions = 100;

  /// The revisions of 2026-07-28 and later the server answers.
  List<String> supportedVersions = const [McpProtocolVersions.v2026_07_28];

  /// How long a client may keep `server/discover`'s answer.
  Duration discoverTtl = Duration.zero;

  /// Who may keep it.
  McpCacheScope discoverCacheScope = McpCacheScope.private;

  /// How long a client may keep a list.
  Duration listTtl = Duration.zero;

  /// Who may keep a list.
  McpCacheScope listCacheScope = McpCacheScope.private;

  /// The most items of a list page, or `null` for every item in one.
  int? pageSize;

  /// How long a request of the server to a client waits for its answer.
  Duration requestTimeout = const Duration(seconds: 20);

  /// Get the roots of a client that said they changed.
  final List<McpRootsChangeHandler> rootsChangeHandlers = [];

  /// What a tool's exception tells its client.
  ToolExecutionExceptionProcessor toolExecutionExceptionProcessor =
      const DefaultToolExecutionExceptionProcessor();

  /// What seals the state of an input-required result, or `null` for an
  /// HMAC codec with a random key of the process.
  McpRequestStateCodec? requestStateCodec;

  /// The most rounds of input of a request in a session.
  int maxInputRounds = McpServer.defaultMaxInputRounds;

  /// The server.
  McpServer build() => McpServer(
    serverInfo,
    instructions: instructions,
    tools: tools,
    resources: resources,
    resourceTemplates: resourceTemplates,
    prompts: prompts,
    completions: completions,
    toolCapability: toolCapability,
    resourceCapability: resourceCapability,
    promptCapability: promptCapability,
    completionCapability: completionCapability,
    toolChangeNotification: toolChangeNotification,
    resourceChangeNotification: resourceChangeNotification,
    promptChangeNotification: promptChangeNotification,
    resourceSubscribe: resourceSubscribe,
    maxResourceSubscriptions: maxResourceSubscriptions,
    supportedVersions: supportedVersions,
    discoverTtl: discoverTtl,
    discoverCacheScope: discoverCacheScope,
    listTtl: listTtl,
    listCacheScope: listCacheScope,
    pageSize: pageSize,
    requestTimeout: requestTimeout,
    rootsChangeHandlers: [...rootsChangeHandlers],
    toolExecutionExceptionProcessor: toolExecutionExceptionProcessor,
    requestStateCodec: requestStateCodec,
    maxInputRounds: maxInputRounds,
  );
}

/// Changes the [McpServerSpec] of the auto-configured MCP server before
/// it is made; the beans run in their order.
///
/// Spring AI (Java): `McpServerCustomizer<McpServer.AsyncSpecification<?>>`.
abstract interface class McpServerCustomizer {
  /// The customizer that runs [customize].
  const factory McpServerCustomizer.of(
    void Function(McpServerSpec spec) customize,
  ) = _FunctionServerCustomizer;

  /// Changes [spec].
  void customize(McpServerSpec spec);
}

final class _FunctionServerCustomizer implements McpServerCustomizer {
  const _FunctionServerCustomizer(this._customize);

  final void Function(McpServerSpec spec) _customize;

  @override
  void customize(McpServerSpec spec) => _customize(spec);
}
