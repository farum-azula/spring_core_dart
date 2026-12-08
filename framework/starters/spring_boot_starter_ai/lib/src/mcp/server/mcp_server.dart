import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show Principal, SpringLog;
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_client_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_input_required.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_fields.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_request_state.dart';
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
/// A 2026-07-28 request has no session to ask in: a tool's, resource's or
/// prompt's handler answers with an `McpInputRequiredResult` (a multi
/// round-trip request), whose input requests the client's capabilities
/// must cover (or `-32021`) and whose state [requestStateCodec] seals; the
/// client asks again with its answers and the state, which a codec that
/// does not open it refuses (`-32602`), and the handler finds them in its
/// context. A retry's read is marked not to be kept. In a session, such a
/// result is fulfilled by the server itself, asking the client, at most
/// [maxInputRounds] times; a stateless request of an earlier revision has
/// nobody to ask, an `McpError`.
///
/// A tool that throws an `Exception` answers its client with the message
/// [toolExecutionExceptionProcessor] makes of it, marked as an error (the
/// default: the exception's message, without its type); one that throws
/// an [McpError] answers with that JSON-RPC error; one that throws an
/// `Error`, or whose processor throws, answers with an internal error
/// that says nothing more. The whole failure is logged on the server.
///
/// ```dart
/// McpServer booksServer() => McpServer(
///   const McpImplementation(name: 'books', version: '1.0.0'),
///   tools: [
///     McpToolSpecification(
///       const McpToolDefinition(
///         name: 'find_book',
///         description: 'Finds a book of the library by its ISBN',
///         inputSchema: {
///           'type': 'object',
///           'properties': {
///             'isbn': {'type': 'string'},
///           },
///           'required': ['isbn'],
///         },
///       ),
///       (context, arguments) => McpCallToolResult.text(
///         arguments['isbn'] == '9780141439518' ? 'Emma' : 'Not found',
///       ),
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
    McpRequestStateCodec? requestStateCodec,
    this.maxInputRounds = defaultMaxInputRounds,
  }) : requestStateCodec = requestStateCodec ?? McpHmacRequestStateCodec() {
    if (maxInputRounds <= 0) {
      throw ArgumentError.value(
        maxInputRounds,
        'maxInputRounds',
        'must be more than zero',
      );
    }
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

  /// What seals the state of an input-required result for the client and
  /// opens it on the retry: HMAC with a random key of the process unless
  /// given.
  final McpRequestStateCodec requestStateCodec;

  /// The most times a request in a session is run again with the client's
  /// input, when its handler keeps answering with an input-required result.
  final int maxInputRounds;

  /// The rounds of input of a request in a session unless given: 10, as
  /// the MCP Java SDK's client allows.
  static const defaultMaxInputRounds = 10;

  /// The methods whose handlers may answer with an input-required result.
  static const inputRequiredMethods = {
    'tools/call',
    'resources/read',
    'prompts/get',
  };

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
    final params = request.params ?? const <String, Object?>{};
    final binding = _binding(request.method, params, transport);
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
      inputResponses: binding == null ? const {} : _inputResponses(params),
      requestState: binding == null ? null : _openState(binding, params),
      notify: notify,
    );
    final result = await _feature(request, context, modern: true);
    if (result is McpInputRequiredResult) {
      return _inputRequired(result, context, binding!);
    }
    final json = result as Map<String, Object?>;
    if (_lists.contains(request.method)) {
      return complete(json, listTtl, listCacheScope);
    }
    // A retry's read depends on input outside the cache key: its hints
    // stay, saying it may not be kept.
    if (context.isRetry && json.containsKey('ttlMs')) {
      return complete({
        ...json,
        'ttlMs': 0,
        'cacheScope': McpCacheScope.private.name,
      });
    }
    return complete(json);
  }

  // What the state of a request that may answer with an input-required
  // result is bound to; null for any other request.
  static McpRequestStateBinding? _binding(
    String method,
    Map<String, Object?> params,
    Map<String, Object?> transport,
  ) {
    if (!inputRequiredMethods.contains(method)) {
      return null;
    }
    return McpRequestStateBinding(
      method: method,
      name: '${params[method == 'resources/read' ? 'uri' : 'name'] ?? ''}',
      arguments: params['arguments'],
      principal: switch (transport['principal']) {
        final Principal principal => principal.name,
        _ => null,
      },
    );
  }

  // The client's answers of a retry: an object of objects, else -32602.
  static Map<String, Object?> _inputResponses(Map<String, Object?> params) =>
      switch (params['inputResponses']) {
        null => const {},
        final Map<String, Object?> responses
            when responses.values.every((r) => r is Map<String, Object?>) =>
          Map.unmodifiable(responses),
        _ => throw const McpError(
          McpError.invalidParams,
          'inputResponses must be an object whose values are objects',
        ),
      };

  // The verified state of a retry, or null without one; a state that is
  // no string, or that the codec does not open for this request, is
  // -32602: nothing unverified reaches the handler.
  String? _openState(
    McpRequestStateBinding binding,
    Map<String, Object?> params,
  ) => switch (params['requestState']) {
    null => null,
    final String sealed =>
      requestStateCodec.open(binding, sealed) ??
          (throw const McpError(
            McpError.invalidParams,
            'Invalid or expired requestState',
          )),
    _ => throw const McpError(
      McpError.invalidParams,
      'requestState must be a string',
    ),
  };

  // The 2026-07-28 answer of a handler that needs input: each input
  // request checked against the client's capabilities (-32021 with the
  // missing ones), the state sealed, the server in _meta.
  Map<String, Object?> _inputRequired(
    McpInputRequiredResult result,
    McpRequestContext context,
    McpRequestStateBinding binding,
  ) {
    _requireCapabilities([
      for (final MapEntry(:key, value: request) in result.inputRequests.entries)
        _capabilityOf(key, request),
    ], context);
    return {
      ...result.toJson(),
      'requestState': ?switch (result.requestState) {
        final state? => requestStateCodec.seal(binding, state),
        null => null,
      },
      '_meta': {...?result.meta, serverInfoKey: serverInfo.toJson()},
    };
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
    return await _fulfilled(
      request,
      _sessionContext(session, params, transport, notify),
    );
  }

  // A request of a revision before 2026-07-28: a handler's input-required
  // result is fulfilled here, each input request asked of the client in
  // its session (elicitation, sampling, roots, their capabilities
  // checked), and the handler run again with the answers and its state
  // (which never leaves the server), maxInputRounds times at most. A
  // request without a session has no client to ask: an McpError.
  Future<Map<String, Object?>> _fulfilled(
    McpJsonRpcRequest request,
    McpRequestContext first,
  ) async {
    var context = first;
    for (var round = 0; ; round++) {
      final result = await _feature(request, context, modern: false);
      if (result is! McpInputRequiredResult) {
        return result as Map<String, Object?>;
      }
      if (round == maxInputRounds) {
        throw McpError(
          McpError.internalError,
          '${request.method} still required input after $maxInputRounds '
          'rounds',
        );
      }
      final keys = result.inputRequests.keys.toList();
      final answers = await Future.wait([
        for (final key in keys)
          _askInput(context, key, result.inputRequests[key]!),
      ]);
      context = context.withInput({
        for (final (i, key) in keys.indexed) key: answers[i],
      }, result.requestState);
    }
  }

  // The client's answer to the input request [key], asked in its session.
  static Future<Map<String, Object?>> _askInput(
    McpRequestContext context,
    String key,
    McpInputRequest request,
  ) async => switch (_capabilityOf(key, request)) {
    McpClientCapability.elicitationForm || McpClientCapability.elicitationUrl =>
      (await context.elicit(request.elicitRequest!)).toJson(),
    McpClientCapability.sampling => (await context.createMessage(
      request.createMessageRequest!,
    )).toJson(),
    McpClientCapability.roots => {
      'roots': [for (final root in await context.listRoots()) root.toJson()],
    },
  };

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

  // The result's JSON, or the handler's McpInputRequiredResult as it is
  // (its state not sealed yet).
  Future<Object> _feature(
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
        return _json(await _call(params, context, modern: modern));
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
        return _json(await _prompt(params, context, modern: modern));
      case 'completion/complete' when completionCapability:
        return (await _complete(params, context)).toJson();
      default:
        throw McpError(
          McpError.methodNotFound,
          'Method not found: ${request.method}',
        );
    }
  }

  // An outcome's JSON, or the input-required result as it is.
  static Object _json(Object outcome) => switch (outcome) {
    final McpInputRequiredResult inputRequired => inputRequired,
    final McpCallToolOutcome result => result.toJson(),
    final McpGetPromptOutcome result => result.toJson(),
    final McpReadResourceOutcome result => result.toJson(),
    _ => throw StateError('No result: $outcome'),
  };

  Future<McpCallToolOutcome> _call(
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
  // (and its required capabilities checked); or the handler's
  // input-required result.
  Future<Object> _read(
    Map<String, Object?> params,
    McpRequestContext context, {
    required bool modern,
  }) async {
    final uri = _required(params, 'uri');
    Future<Object> read(
      FutureOr<McpReadResourceOutcome> Function() handler,
      List<McpClientCapability> required,
      Duration ttl,
      McpCacheScope scope,
    ) async {
      if (modern) {
        _requireCapabilities(required, context);
      }
      final outcome = await handler();
      if (outcome is McpInputRequiredResult) {
        return outcome;
      }
      return {
        if (modern) ...{'ttlMs': ttl.inMilliseconds, 'cacheScope': scope.name},
        ...outcome.toJson(),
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

  Future<McpGetPromptOutcome> _prompt(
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

  // The capability the input request [key] of a handler's result needs: an
  // elicitation's of its mode, sampling, roots; any other method is the
  // handler's mistake, an internal error.
  static McpClientCapability _capabilityOf(
    String key,
    McpInputRequest request,
  ) => switch (request.method) {
    McpInputRequest.elicitMethod
        when request.params?['mode'] == McpElicitRequest.urlMode =>
      McpClientCapability.elicitationUrl,
    McpInputRequest.elicitMethod => McpClientCapability.elicitationForm,
    McpInputRequest.createMessageMethod => McpClientCapability.sampling,
    McpInputRequest.listRootsMethod => McpClientCapability.roots,
    final method => throw StateError(
      "The input request '$key' is a $method request: an input request "
      'is an elicitation, a sampling or a roots request',
    ),
  };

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
/// client's session. Only the revisions before 2026-07-28 have that
/// notification; the 2026-07-28 revision deprecates roots (they stay at
/// least until the first revision on or after 2027-07-28, which may
/// remove them), and a handler there asks for them with an input-required
/// result (`McpInputRequest.listRoots`).
///
/// Spring AI (Java): the `rootsChangeHandler` of the MCP Java SDK's
/// `McpServer.AsyncSpecification` (a
/// `BiConsumer<McpAsyncServerExchange, List<Root>>` bean).
typedef McpRootsChangeHandler = FutureOr<void> Function(
  McpRequestContext context,
  List<McpRoot> roots,
);
