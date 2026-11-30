import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_client_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_fields.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_features.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_execution_exception.dart';

/// One client of a revision with `initialize` (before 2026-07-28): what
/// it negotiated, the log level it set, the resources it subscribed to
/// and the server's requests it has not answered yet. A transport keeps
/// one per client (stdio has one, Streamable HTTP one per
/// `Mcp-Session-Id`).
///
/// Spring AI (Java): the MCP Java SDK's `McpServerSession`.
final class McpServerSession {
  /// The session [id].
  McpServerSession(this.id);

  /// The id, such as the `Mcp-Session-Id`.
  final String id;

  /// The revision negotiated, or `null` before `initialize`.
  String? protocolVersion;

  /// The client, or `null` before `initialize`.
  McpImplementation? clientInfo;

  /// What the client offers.
  McpClientCapabilities clientCapabilities = const McpClientCapabilities();

  /// Whether the client sent `notifications/initialized`.
  bool initialized = false;

  /// The least severe level of log messages the client wants, or `null`
  /// for none.
  McpLoggingLevel? logLevel;

  /// The resources the client subscribed to.
  final Set<String> subscriptions = {};

  final _pending = <Object, Completer<McpJsonRpcMessage>>{};
  var _requests = 0;

  /// Fails the server's requests the client has not answered: the
  /// session ended.
  void close() {
    for (final waiting in _pending.values) {
      waiting.completeError(
        const McpError(McpError.internalError, 'The session ended'),
      );
    }
    _pending.clear();
  }

  /// Whether the client should get [notification] of the server's
  /// [McpServer.changes]: a list change always, a resource's update when
  /// it subscribed to it.
  bool wants(McpJsonRpcNotification notification) =>
      notification.method != McpServer.resourceUpdated ||
      subscriptions.contains(notification.params?['uri']);
}

/// An MCP server: its tools, resources, resource templates, prompts and
/// completions, answering the JSON-RPC requests a transport hands it.
///
/// It speaks every revision. A request of 2026-07-28 (`server/discover`,
/// or one whose `_meta` names its protocol version) is answered without a
/// session: its version is checked against [supportedVersions], its
/// result says `resultType`, the server in `_meta`, and how long a list
/// or a read may be cached. A request of an earlier revision is answered
/// in its [McpServerSession] after `initialize` (or without one, as a
/// stateless transport does).
///
/// The lists may change while it runs ([addTool], [removeTool], ...): a
/// change is a notification on [changes], which the transports send to
/// their clients.
///
/// In a session, a handler may ask the client (sampling, elicitation, its
/// roots, through its `McpRequestContext`); the client's answer comes
/// back as a message of its own, which [handle] hands to the request
/// waiting for it, for at most [requestTimeout]. When the client says its
/// roots changed, the [rootsChangeHandlers] get them.
///
/// A tool that throws an `Exception` answers its client with the message
/// [toolExecutionExceptionProcessor] makes of it, marked as an error (the
/// default: the exception's message, without its type); one that throws
/// an `Error`, or whose processor throws, answers with an internal error
/// that says nothing more. The whole failure is logged on the server.
///
/// ```dart
/// final server = McpServer(
///   const McpImplementation(name: 'books', version: '1.0.0'),
///   tools: [
///     McpToolSpecification(
///       const McpToolDefinition(
///         name: 'find_book',
///         inputSchema: {'type': 'object'},
///       ),
///       (context, arguments) => McpCallToolResult.text('Dune'),
///     ),
///   ],
/// );
/// ```
///
/// Spring AI (Java): the MCP Java SDK's `McpAsyncServer` (and its
/// stateless and modern servers: one type here).
final class McpServer {
  /// The server [serverInfo] with these features.
  McpServer(
    this.serverInfo, {
    this.instructions,
    List<McpToolSpecification> tools = const [],
    List<McpResourceSpecification> resources = const [],
    List<McpResourceTemplateSpecification> resourceTemplates = const [],
    List<McpPromptSpecification> prompts = const [],
    List<McpCompletionSpecification> completions = const [],
    this.toolCapability = true,
    this.resourceCapability = true,
    this.promptCapability = true,
    this.completionCapability = true,
    this.toolChangeNotification = true,
    this.resourceChangeNotification = true,
    this.promptChangeNotification = true,
    this.resourceSubscribe = false,
    this.maxResourceSubscriptions = 100,
    this.supportedVersions = const [McpProtocolVersions.v2026_07_28],
    this.discoverTtl = Duration.zero,
    this.discoverCacheScope = McpCacheScope.private,
    this.listTtl = Duration.zero,
    this.listCacheScope = McpCacheScope.private,
    this.pageSize,
    this.requestTimeout = const Duration(seconds: 20),
    this.rootsChangeHandlers = const [],
    this.toolExecutionExceptionProcessor =
        const DefaultToolExecutionExceptionProcessor(),
  }) {
    for (final tool in tools) {
      _tools[tool.definition.name] = tool;
    }
    for (final resource in resources) {
      _resources[resource.definition.uri] = resource;
    }
    for (final template in resourceTemplates) {
      _templates[template.definition.uriTemplate] = template;
    }
    for (final prompt in prompts) {
      _prompts[prompt.definition.name] = prompt;
    }
    for (final completion in completions) {
      _completions[completion.reference] = completion;
    }
  }

  /// The notification of a changed tool list.
  static const toolsListChanged = 'notifications/tools/list_changed';

  /// The notification of a changed resource list.
  static const resourcesListChanged = 'notifications/resources/list_changed';

  /// The notification of a changed prompt list.
  static const promptsListChanged = 'notifications/prompts/list_changed';

  /// The notification of a changed resource.
  static const resourceUpdated = 'notifications/resources/updated';

  /// The `_meta` key of a request's protocol version (2026-07-28).
  static const protocolVersionKey = 'io.modelcontextprotocol/protocolVersion';

  /// The `_meta` key of a request's client (2026-07-28).
  static const clientInfoKey = 'io.modelcontextprotocol/clientInfo';

  /// The `_meta` key of a request's client capabilities (2026-07-28).
  static const clientCapabilitiesKey =
      'io.modelcontextprotocol/clientCapabilities';

  /// The `_meta` key of a request's log level (2026-07-28).
  static const logLevelKey = 'io.modelcontextprotocol/logLevel';

  /// The `_meta` key of a result's server (2026-07-28).
  static const serverInfoKey = 'io.modelcontextprotocol/serverInfo';

  /// The notification of a client's changed roots.
  static const rootsListChanged = 'notifications/roots/list_changed';

  static const _log = SpringLog('spring.ai.mcp.server');

  /// Who the server is.
  final McpImplementation serverInfo;

  /// How a client should use the server, or `null`.
  final String? instructions;

  /// Whether the server offers tools.
  final bool toolCapability;

  /// Whether the server offers resources.
  final bool resourceCapability;

  /// Whether the server offers prompts.
  final bool promptCapability;

  /// Whether the server completes arguments.
  final bool completionCapability;

  /// Whether a change of the tools is notified.
  final bool toolChangeNotification;

  /// Whether a change of the resources is notified.
  final bool resourceChangeNotification;

  /// Whether a change of the prompts is notified.
  final bool promptChangeNotification;

  /// Whether a client may subscribe to a resource's changes.
  final bool resourceSubscribe;

  /// The most resources a session subscribes to (`resources/subscribe`),
  /// and a `subscriptions/listen` stream names.
  final int maxResourceSubscriptions;

  /// The revisions of 2026-07-28 and later the server answers.
  final List<String> supportedVersions;

  /// How long a client may keep `server/discover`'s answer.
  final Duration discoverTtl;

  /// Who may keep it.
  final McpCacheScope discoverCacheScope;

  /// How long a client may keep a list (of tools, resources, templates or
  /// prompts); a read is kept as its resource says.
  final Duration listTtl;

  /// Who may keep a list.
  final McpCacheScope listCacheScope;

  /// The most items of a list page, or `null` for every item in one.
  final int? pageSize;

  /// How long a request of the server to a client (sampling, elicitation,
  /// roots, ping) waits for its answer.
  final Duration requestTimeout;

  /// Get the roots of a client that said they changed.
  final List<McpRootsChangeHandler> rootsChangeHandlers;

  /// What a tool's exception tells its client.
  final ToolExecutionExceptionProcessor toolExecutionExceptionProcessor;

  final _tools = <String, McpToolSpecification>{};
  final _resources = <String, McpResourceSpecification>{};
  final _templates = <String, McpResourceTemplateSpecification>{};
  final _prompts = <String, McpPromptSpecification>{};
  final _completions = <McpCompletionReference, McpCompletionSpecification>{};
  final _changes = StreamController<McpJsonRpcNotification>.broadcast(
    sync: true,
  );

  /// The tools, in the order they were added.
  List<McpToolDefinition> get tools => [
    for (final tool in _tools.values) tool.definition,
  ];

  /// The resources, in the order they were added.
  List<McpResourceDefinition> get resources => [
    for (final resource in _resources.values) resource.definition,
  ];

  /// The resource templates, in the order they were added.
  List<McpResourceTemplateDefinition> get resourceTemplates => [
    for (final template in _templates.values) template.definition,
  ];

  /// The prompts, in the order they were added.
  List<McpPromptDefinition> get prompts => [
    for (final prompt in _prompts.values) prompt.definition,
  ];

  /// The definition of the tool [name], or `null`.
  McpToolDefinition? toolDefinition(String name) => _tools[name]?.definition;

  /// The notifications of changes: of a list, or of a resource.
  Stream<McpJsonRpcNotification> get changes => _changes.stream;

  /// What the server offers.
  McpServerCapabilities get capabilities => McpServerCapabilities(
    tools: toolCapability,
    toolsListChanged: toolCapability && toolChangeNotification,
    resources: resourceCapability,
    resourcesSubscribe: resourceCapability && resourceSubscribe,
    resourcesListChanged: resourceCapability && resourceChangeNotification,
    prompts: promptCapability,
    promptsListChanged: promptCapability && promptChangeNotification,
    completions: completionCapability,
    logging: true,
  );

  /// Adds [tool] (or replaces the one of its name), and says so.
  void addTool(McpToolSpecification tool) {
    _tools[tool.definition.name] = tool;
    _changed(toolChangeNotification, toolsListChanged);
  }

  /// Removes the tool [name], and says so when it was there.
  void removeTool(String name) {
    if (_tools.remove(name) != null) {
      _changed(toolChangeNotification, toolsListChanged);
    }
  }

  /// Adds [resource] (or replaces the one of its URI), and says so.
  void addResource(McpResourceSpecification resource) {
    _resources[resource.definition.uri] = resource;
    _changed(resourceChangeNotification, resourcesListChanged);
  }

  /// Removes the resource [uri], and says so when it was there.
  void removeResource(String uri) {
    if (_resources.remove(uri) != null) {
      _changed(resourceChangeNotification, resourcesListChanged);
    }
  }

  /// Adds [template] (or replaces the one of its URI template), and says
  /// so.
  void addResourceTemplate(McpResourceTemplateSpecification template) {
    _templates[template.definition.uriTemplate] = template;
    _changed(resourceChangeNotification, resourcesListChanged);
  }

  /// Removes the template [uriTemplate], and says so when it was there.
  void removeResourceTemplate(String uriTemplate) {
    if (_templates.remove(uriTemplate) != null) {
      _changed(resourceChangeNotification, resourcesListChanged);
    }
  }

  /// Adds [prompt] (or replaces the one of its name), and says so.
  void addPrompt(McpPromptSpecification prompt) {
    _prompts[prompt.definition.name] = prompt;
    _changed(promptChangeNotification, promptsListChanged);
  }

  /// Removes the prompt [name], and says so when it was there.
  void removePrompt(String name) {
    if (_prompts.remove(name) != null) {
      _changed(promptChangeNotification, promptsListChanged);
    }
  }

  /// Adds [completion] (or replaces the one of its reference).
  void addCompletion(McpCompletionSpecification completion) =>
      _completions[completion.reference] = completion;

  /// Tells the clients subscribed to [uri] that it changed.
  void notifyResourceUpdated(String uri) => _changes.add(
    McpJsonRpcNotification(resourceUpdated, {'uri': uri}),
  );

  /// Stops notifying changes.
  Future<void> close() => _changes.close();

  /// The answer to [message] (`null` for a notification or a response),
  /// in [session] when its transport has sessions. [transport] is what
  /// the transport knows of the request; [notify] sends the client the
  /// request's progress and log messages, and, in a session, the server's
  /// own requests. A response is the answer to one of them.
  Future<McpJsonRpcMessage?> handle(
    McpJsonRpcMessage message, {
    McpServerSession? session,
    Map<String, Object?> transport = const {},
    void Function(McpJsonRpcMessage message)? notify,
  }) async {
    switch (message) {
      case McpJsonRpcNotification(:final method, :final params):
        if (method == 'notifications/initialized' && session != null) {
          session.initialized = true;
        }
        if (method == rootsListChanged &&
            session != null &&
            rootsChangeHandlers.isNotEmpty) {
          unawaited(
            _rootsChanged(
              _sessionContext(session, params, transport, notify),
            ),
          );
        }
        return null;
      case McpJsonRpcResponse(:final id) ||
          McpJsonRpcErrorResponse(:final Object id):
        if (session?._pending.remove(id) case final waiting?) {
          waiting.complete(message);
        }
        return null;
      case McpJsonRpcResponse() || McpJsonRpcErrorResponse():
        return null;
      case final McpJsonRpcRequest request:
        try {
          final result = _isModern(request)
              ? await _modern(request, transport, notify)
              : await _initialized(request, session, transport, notify);
          return McpJsonRpcResponse(request.id, result);
        } on McpError catch (error) {
          return McpJsonRpcErrorResponse(request.id, error);
        } on Object catch (error, stackTrace) {
          _log.warning(
            'The MCP server failed to answer ${request.method}',
            error: error,
            stackTrace: stackTrace,
          );
          return McpJsonRpcErrorResponse(
            request.id,
            const McpError(McpError.internalError, 'Internal error'),
          );
        }
    }
  }

  static bool _isModern(McpJsonRpcRequest request) =>
      request.method == 'server/discover' ||
      request.meta.containsKey(protocolVersionKey);

  Future<Map<String, Object?>> _modern(
    McpJsonRpcRequest request,
    Map<String, Object?> transport,
    void Function(McpJsonRpcMessage)? notify,
  ) async {
    final meta = request.meta;
    Map<String, Object?> complete(
      Map<String, Object?> result, [
      Duration? ttl,
      McpCacheScope scope = McpCacheScope.private,
    ]) => {
      if (ttl != null) ...{
        'ttlMs': ttl.inMilliseconds,
        'cacheScope': scope.name,
      },
      ...result,
      'resultType': 'complete',
      '_meta': {
        ...?(result['_meta'] as Map?),
        serverInfoKey: serverInfo.toJson(),
      },
    };
    if (request.method == 'server/discover') {
      return complete(
        {
          'supportedVersions': supportedVersions,
          'capabilities': capabilities.toJson(),
          'instructions': ?instructions,
        },
        discoverTtl,
        discoverCacheScope,
      );
    }
    final version = meta[protocolVersionKey];
    if (version is! String || !supportedVersions.contains(version)) {
      throw McpError(
        McpError.unsupportedProtocolVersion,
        'Unsupported protocol version: $version',
        {'supported': supportedVersions, 'requested': version},
      );
    }
    final context = McpRequestContext(
      protocolVersion: version,
      clientInfo: switch (meta[clientInfoKey]) {
        final Map<String, Object?> info => McpImplementation.fromJson(info),
        _ => null,
      },
      clientCapabilities: McpClientCapabilities(
        switch (meta[clientCapabilitiesKey]) {
          final Map<String, Object?> capabilities => capabilities,
          _ => const {},
        },
      ),
      meta: meta,
      logLevel: McpLoggingLevel.of(meta[logLevelKey]),
      transport: transport,
      notify: notify,
    );
    final result = await _feature(request, context, modern: true);
    return _lists.contains(request.method)
        ? complete(result, listTtl, listCacheScope)
        : complete(result);
  }

  static const _lists = {
    'tools/list',
    'resources/list',
    'resources/templates/list',
    'prompts/list',
  };

  Future<Map<String, Object?>> _initialized(
    McpJsonRpcRequest request,
    McpServerSession? session,
    Map<String, Object?> transport,
    void Function(McpJsonRpcMessage)? notify,
  ) async {
    final params = request.params ?? const {};
    switch (request.method) {
      case 'initialize':
        final requested = params['protocolVersion'];
        final version = McpProtocolVersions.initialized.contains(requested)
            ? requested! as String
            : McpProtocolVersions.initialized.first;
        if (session != null) {
          session
            ..protocolVersion = version
            ..clientInfo = switch (params['clientInfo']) {
              final Map<String, Object?> info => McpImplementation.fromJson(
                info,
              ),
              _ => null,
            }
            ..clientCapabilities = McpClientCapabilities(
              switch (params['capabilities']) {
                final Map<String, Object?> capabilities => capabilities,
                _ => const {},
              },
            );
        }
        return {
          'protocolVersion': version,
          'capabilities': capabilities.toJson(),
          'serverInfo': serverInfo.toJson(),
          'instructions': ?instructions,
        };
      case 'ping':
        return const {};
    }
    if (session != null && session.protocolVersion == null) {
      throw const McpError(
        McpError.invalidRequest,
        'The session is not initialized',
      );
    }
    switch (request.method) {
      case 'logging/setLevel':
        final level =
            McpLoggingLevel.of(params['level']) ??
            (throw const McpError(McpError.invalidParams, 'Unknown level'));
        session?.logLevel = level;
        return const {};
      case 'resources/subscribe' || 'resources/unsubscribe':
        if (!resourceCapability || !resourceSubscribe) {
          throw McpError(
            McpError.methodNotFound,
            'Method not found: ${request.method}',
          );
        }
        final uri = switch (params['uri']) {
          final String uri => uri,
          _ => throw const McpError(McpError.invalidParams, 'Missing uri'),
        };
        if (request.method == 'resources/subscribe') {
          if (session case final session?
              when !session.subscriptions.contains(uri) &&
                  session.subscriptions.length >= maxResourceSubscriptions) {
            throw McpError(
              McpError.invalidParams,
              'At most $maxResourceSubscriptions resource subscriptions a '
              'session',
            );
          }
          session?.subscriptions.add(uri);
        } else {
          session?.subscriptions.remove(uri);
        }
        return const {};
    }
    return await _feature(
      request,
      _sessionContext(session, params, transport, notify),
      modern: false,
    );
  }

  // The context of a request of a revision before 2026-07-28: what its
  // session knows and, in a session, the way to ask its client.
  McpRequestContext _sessionContext(
    McpServerSession? session,
    Map<String, Object?>? params,
    Map<String, Object?> transport,
    void Function(McpJsonRpcMessage message)? notify,
  ) => McpRequestContext(
    protocolVersion:
        session?.protocolVersion ?? McpProtocolVersions.initialized.first,
    clientInfo: session?.clientInfo,
    clientCapabilities:
        session?.clientCapabilities ?? const McpClientCapabilities(),
    meta: switch (params?['_meta']) {
      final Map<String, Object?> meta => meta,
      _ => const {},
    },
    logLevel: session?.logLevel,
    sessionId: session?.id,
    transport: transport,
    notify: notify,
    request: session == null || notify == null
        ? null
        : (method, params) => _ask(session, notify, method, params),
  );

  Future<Map<String, Object?>> _ask(
    McpServerSession session,
    void Function(McpJsonRpcMessage message) send,
    String method,
    Map<String, Object?>? params,
  ) async {
    final id = 'server-${++session._requests}';
    final answer = Completer<McpJsonRpcMessage>();
    session._pending[id] = answer;
    try {
      send(McpJsonRpcRequest(id, method, params));
      switch (await answer.future.timeout(requestTimeout)) {
        case McpJsonRpcResponse(:final result):
          return result;
        case McpJsonRpcErrorResponse(:final error):
          throw error;
        default:
          throw McpError(McpError.internalError, 'No answer to $method');
      }
    } on TimeoutException {
      throw McpError(
        McpError.internalError,
        'The client did not answer $method within $requestTimeout',
      );
    } finally {
      session._pending.remove(id);
    }
  }

  Future<void> _rootsChanged(McpRequestContext context) async {
    try {
      final roots = await context.listRoots();
      for (final handler in rootsChangeHandlers) {
        await handler(context, roots);
      }
    } on Object catch (error) {
      _log.warning('The roots of an MCP client were not handled: $error');
    }
  }

  Future<Map<String, Object?>> _feature(
    McpJsonRpcRequest request,
    McpRequestContext context, {
    required bool modern,
  }) async {
    final params = request.params ?? const {};
    switch (request.method) {
      case 'tools/list' when toolCapability:
        return _page(params, 'tools', [
          for (final tool in _tools.values) tool.definition.toJson(),
        ]);
      case 'tools/call' when toolCapability:
        return (await _call(params, context, modern: modern)).toJson();
      case 'resources/list' when resourceCapability:
        return _page(params, 'resources', [
          for (final resource in _resources.values)
            resource.definition.toJson(),
        ]);
      case 'resources/templates/list' when resourceCapability:
        return _page(params, 'resourceTemplates', [
          for (final template in _templates.values)
            template.definition.toJson(),
        ]);
      case 'resources/read' when resourceCapability:
        return await _read(params, context, modern: modern);
      case 'prompts/list' when promptCapability:
        return _page(params, 'prompts', [
          for (final prompt in _prompts.values) prompt.definition.toJson(),
        ]);
      case 'prompts/get' when promptCapability:
        return (await _prompt(params, context, modern: modern)).toJson();
      case 'completion/complete' when completionCapability:
        return (await _complete(params, context)).toJson();
      default:
        throw McpError(
          McpError.methodNotFound,
          'Method not found: ${request.method}',
        );
    }
  }

  Future<McpCallToolResult> _call(
    Map<String, Object?> params,
    McpRequestContext context, {
    required bool modern,
  }) async {
    final name = _required(params, 'name');
    final tool =
        _tools[name] ??
        (throw McpError(McpError.invalidParams, 'Unknown tool: $name'));
    if (modern) {
      _requireCapabilities(tool.requiredCapabilities, context);
    }
    final arguments = switch (params['arguments']) {
      null => const <String, Object?>{},
      final Map<String, Object?> arguments => arguments,
      _ => throw const McpError(
        McpError.invalidParams,
        'The arguments of a tool call are an object',
      ),
    };
    try {
      return await tool.handler(context, arguments);
    } on McpError {
      rethrow;
    } on Exception catch (error, stackTrace) {
      _log.warning(
        "The MCP tool '$name' failed",
        error: error,
        stackTrace: stackTrace,
      );
      final definition = tool.definition;
      final failure = error is ToolExecutionException
          ? error
          : ToolExecutionException(
              ToolDefinition(
                name: name,
                description: definition.description ?? '',
                inputSchema: definition.inputSchema,
              ),
              error,
              stackTrace,
            );
      return McpCallToolResult.text(
        toolExecutionExceptionProcessor.process(failure),
        isError: true,
      );
    }
  }

  // The read of a resource; of 2026-07-28, with its ttlMs and cacheScope
  // (and its required capabilities checked).
  Future<Map<String, Object?>> _read(
    Map<String, Object?> params,
    McpRequestContext context, {
    required bool modern,
  }) async {
    final uri = _required(params, 'uri');
    Future<Map<String, Object?>> read(
      FutureOr<McpReadResourceResult> Function() handler,
      List<McpClientCapability> required,
      Duration ttl,
      McpCacheScope scope,
    ) async {
      if (modern) {
        _requireCapabilities(required, context);
      }
      final result = (await handler()).toJson();
      return {
        if (modern) ...{'ttlMs': ttl.inMilliseconds, 'cacheScope': scope.name},
        ...result,
      };
    }

    if (_resources[uri] case final resource?) {
      return await read(
        () => resource.handler(context, uri),
        resource.requiredCapabilities,
        resource.ttl,
        resource.cacheScope,
      );
    }
    for (final template in _templates.values) {
      if (template.template.match(uri) case final variables?) {
        return await read(
          () => template.handler(context, uri, variables),
          template.requiredCapabilities,
          template.ttl,
          template.cacheScope,
        );
      }
    }
    throw McpError(
      modern ? McpError.invalidParams : McpError.resourceNotFound,
      'Resource not found: $uri',
      {'uri': uri},
    );
  }

  Future<McpGetPromptResult> _prompt(
    Map<String, Object?> params,
    McpRequestContext context, {
    required bool modern,
  }) async {
    final name = _required(params, 'name');
    final prompt =
        _prompts[name] ??
        (throw McpError(McpError.invalidParams, 'Unknown prompt: $name'));
    if (modern) {
      _requireCapabilities(prompt.requiredCapabilities, context);
    }
    final arguments = _strings(params['arguments']);
    for (final argument in prompt.definition.arguments) {
      if (argument.required && !arguments.containsKey(argument.name)) {
        throw McpError(
          McpError.invalidParams,
          'Missing required argument: ${argument.name}',
        );
      }
    }
    return await prompt.handler(context, arguments);
  }

  Future<McpCompleteResult> _complete(
    Map<String, Object?> params,
    McpRequestContext context,
  ) async {
    final reference = McpCompletionReference.fromJson(
      switch (params['ref']) {
        final Map<String, Object?> ref => ref,
        _ => throw const McpError(McpError.invalidParams, 'Missing ref'),
      },
    );
    final argument = switch (params['argument']) {
      final Map<String, Object?> argument => argument,
      _ => throw const McpError(McpError.invalidParams, 'Missing argument'),
    };
    final completion = _completions[reference];
    if (completion == null) {
      return const McpCompleteResult([]);
    }
    return await completion.handler(
      context,
      McpCompleteRequest(
        reference,
        _required(argument, 'name'),
        '${argument['value'] ?? ''}',
        arguments: _strings(
          McpJsonFields.object(params, 'context')?['arguments'],
        ),
      ),
    );
  }

  Map<String, Object?> _page(
    Map<String, Object?> params,
    String key,
    List<Map<String, Object?>> items,
  ) {
    final size = pageSize;
    if (size == null) {
      return {key: items};
    }
    final start = switch (params['cursor']) {
      null => 0,
      final String cursor => _offset(cursor),
      _ => throw const McpError(McpError.invalidParams, 'Invalid cursor'),
    };
    final end = start + size < items.length ? start + size : items.length;
    return {
      key: start >= items.length ? const [] : items.sublist(start, end),
      if (end < items.length)
        'nextCursor': base64Url.encode(utf8.encode('$end')),
    };
  }

  static int _offset(String cursor) {
    try {
      return int.parse(utf8.decode(base64Url.decode(cursor)));
    } on FormatException {
      throw const McpError(McpError.invalidParams, 'Invalid cursor');
    }
  }

  // A 2026-07-28 request whose client lacks a capability the feature
  // needs: -32021, the missing ones in its data.
  static void _requireCapabilities(
    List<McpClientCapability> required,
    McpRequestContext context,
  ) {
    final missing = [
      for (final capability in required)
        if (!capability.isDeclaredBy(context.clientCapabilities)) capability,
    ];
    if (missing.isNotEmpty) {
      throw McpError(
        McpError.missingRequiredClientCapability,
        'Missing required client capability',
        {'requiredCapabilities': McpClientCapability.toJson(missing)},
      );
    }
  }

  void _changed(bool notifies, String method) {
    if (notifies && !_changes.isClosed) {
      _changes.add(McpJsonRpcNotification(method));
    }
  }

  static String _required(Map<String, Object?> params, String key) =>
      switch (params[key]) {
        final String value => value,
        _ => throw McpError(McpError.invalidParams, 'Missing $key'),
      };

  static Map<String, String> _strings(Object? json) => switch (json) {
    final Map<String, Object?> map => {
      for (final MapEntry(:key, :value) in map.entries) key: '$value',
    },
    _ => const {},
  };
}

/// Gets the roots of a client that said they changed
/// (`notifications/roots/list_changed`), with the context of that
/// client's session.
///
/// Spring AI (Java): the `rootsChangeHandler` of the MCP Java SDK's
/// `McpServer.AsyncSpecification` (a
/// `BiConsumer<McpAsyncServerExchange, List<Root>>` bean).
typedef McpRootsChangeHandler = FutureOr<void> Function(
  McpRequestContext context,
  List<McpRoot> roots,
);
