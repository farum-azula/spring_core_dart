import 'dart:async';

import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_client_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_fields.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';

/// Sends a request of the server to the client of a request and gives its
/// result: the [McpRequestContext]'s way to sample, elicit and list roots.
typedef McpClientRequester = Future<Map<String, Object?>> Function(
  String method,
  Map<String, Object?>? params,
);

/// A client capability a tool, a resource or a prompt cannot work without
/// (`requiredCapabilities` of `@McpTool`, `@McpResource`, `@McpPrompt`).
///
/// Spring AI (Java): `McpClientCapability`.
enum McpClientCapability {
  /// Asking the user with a form (`elicitation.form`).
  elicitationForm,

  /// Sending the user to a page (`elicitation.url`).
  elicitationUrl,

  /// Asking the client's model (`sampling`).
  sampling,

  /// Listing the client's roots (`roots`).
  roots;

  /// Whether [capabilities] declare it.
  bool isDeclaredBy(McpClientCapabilities capabilities) => switch (this) {
    elicitationForm => capabilities.elicitationForm,
    elicitationUrl => capabilities.elicitationUrl,
    sampling => capabilities.sampling,
    roots => capabilities.roots,
  };

  /// [capabilities] as client capabilities' JSON.
  static Map<String, Object?> toJson(
    Iterable<McpClientCapability> capabilities,
  ) {
    final set = capabilities.toSet();
    return {
      if (set.contains(elicitationForm) || set.contains(elicitationUrl))
        'elicitation': {
          if (set.contains(elicitationForm)) 'form': const <String, Object?>{},
          if (set.contains(elicitationUrl)) 'url': const <String, Object?>{},
        },
      if (set.contains(sampling)) 'sampling': const <String, Object?>{},
      if (set.contains(roots)) 'roots': const <String, Object?>{},
    };
  }
}

/// The `_meta` of a request, for a parameter of an `@McpTool`,
/// `@McpResource`, `@McpPrompt` or `@McpComplete` method.
///
/// Spring AI (Java): `McpMeta`.
final class McpMeta {
  /// The `_meta` [meta].
  const McpMeta(this.meta);

  /// The entries.
  final Map<String, Object?> meta;

  /// The entry [key], or `null`.
  Object? operator [](String key) => meta[key];
}

/// The request a handler answers: who asked (its protocol version, its
/// [clientInfo] and [clientCapabilities]), its `_meta`, and the way back
/// to the client for this request: [progress] and [log], and, in a
/// session of a revision before 2026-07-28 (stdio, Streamable HTTP with
/// sessions), the server's own requests: [createMessage], [elicit],
/// [listRoots] and [ping].
///
/// A 2026-07-28 request has no session to ask in: its handler returns an
/// `McpInputRequiredResult` instead, and the client asks again with its
/// answers, which are here on that retry ([inputResponses],
/// [elicitResult], [createMessageResult], [listRootsResult]) with the
/// verified [requestState]. In a session, the server fulfils such a result
/// itself, asking the client with [elicit], [createMessage] and
/// [listRoots], and runs the handler again with the answers, so one
/// handler serves every revision.
///
/// Spring AI (Java): `McpAsyncRequestContext`, `McpAsyncServerExchange`,
/// `McpModernRequestContext` and `McpTransportContext` (one type here:
/// every handler is asynchronous).
final class McpRequestContext {
  /// The context of a request.
  McpRequestContext({
    required this.protocolVersion,
    this.clientInfo,
    this.clientCapabilities = const McpClientCapabilities(),
    this.meta = const {},
    this.logLevel,
    this.sessionId,
    this.transport = const {},
    this.inputResponses = const {},
    this.requestState,
    this._notify,
    this._request,
  });

  /// The protocol revision of the request.
  final String protocolVersion;

  /// The client, or `null` when it did not say.
  final McpImplementation? clientInfo;

  /// What the client offers.
  final McpClientCapabilities clientCapabilities;

  /// The request's `_meta`.
  final Map<String, Object?> meta;

  /// The least severe level the client wants log messages of, or `null`
  /// for none.
  final McpLoggingLevel? logLevel;

  /// The session (a revision before 2026-07-28 with sessions), or `null`.
  final String? sessionId;

  /// What the transport knows of the request, such as its HTTP headers
  /// (`headers`) and the authenticated principal (`principal`).
  final Map<String, Object?> transport;

  /// The client's answers to the input requests of the handler's
  /// `McpInputRequiredResult`, by their keys (each the JSON of an
  /// `ElicitResult`, a `CreateMessageResult` or a `ListRootsResult`);
  /// empty on a first request.
  ///
  /// Spring AI (Java): `McpModernRequestContext.inputResponses()`.
  final Map<String, Object?> inputResponses;

  /// The state the handler gave its `McpInputRequiredResult`, verified
  /// (the server sealed it, and opened it for this request), or `null`.
  ///
  /// Spring AI (Java): `McpModernRequestContext.requestState()`.
  final String? requestState;

  final void Function(McpJsonRpcNotification notification)? _notify;
  final McpClientRequester? _request;

  /// Whether the request is a retry with input: answers or a state.
  bool get isRetry => inputResponses.isNotEmpty || requestState != null;

  /// The client's answer under [key] as JSON, or `null` when it gave none.
  ///
  /// Spring AI (Java): `McpModernRequestContext.inputResponse(key, type)`.
  Map<String, Object?>? inputResponse(String key) =>
      switch (inputResponses[key]) {
        final Map<String, Object?> response => response,
        _ => null,
      };

  /// The user's answer to the elicitation of [key], or `null` before the
  /// client answered (the first request).
  McpElicitResult? elicitResult(String key) => switch (inputResponse(key)) {
    final response? => McpElicitResult.fromJson(response),
    null => null,
  };

  /// The client's model's answer to the sampling of [key], or `null`.
  McpCreateMessageResult? createMessageResult(String key) =>
      switch (inputResponse(key)) {
        final response? => McpCreateMessageResult.fromJson(response),
        null => null,
      };

  /// The client's roots asked for under [key], or `null`.
  List<McpRoot>? listRootsResult(String key) => switch (inputResponse(key)) {
    final response? => [
      for (final root in McpJsonFields.objects(response, 'roots'))
        McpRoot.fromJson(root),
    ],
    null => null,
  };

  /// This request asked again with the client's [inputResponses] and the
  /// verified [requestState] (the server's, for a retry).
  McpRequestContext withInput(
    Map<String, Object?> inputResponses,
    String? requestState,
  ) => McpRequestContext(
    protocolVersion: protocolVersion,
    clientInfo: clientInfo,
    clientCapabilities: clientCapabilities,
    meta: meta,
    logLevel: logLevel,
    sessionId: sessionId,
    transport: transport,
    inputResponses: Map.unmodifiable(inputResponses),
    requestState: requestState,
    notify: _notify,
    request: _request,
  );

  /// The request's progress token, or `null` when the client asked for no
  /// progress.
  ///
  /// Spring AI (Java): `@McpProgressToken`.
  Object? get progressToken => meta['progressToken'];

  /// Tells the client how far the request is ([progress] of [total]);
  /// nothing when it asked for no progress.
  ///
  /// MCP: `notifications/progress`.
  void progress(num progress, {num? total, String? message}) {
    if (progressToken case final token?) {
      _notify?.call(
        McpJsonRpcNotification('notifications/progress', {
          'progressToken': token,
          'progress': progress,
          'total': ?total,
          'message': ?message,
        }),
      );
    }
  }

  /// Sends the client a log message of [level] and [data]; nothing when
  /// the client wants none of [level]. The 2026-07-28 revision deprecates
  /// logging (it stays at least until the first revision on or after
  /// 2027-07-28, which may remove it).
  ///
  /// MCP: `notifications/message`.
  void log(McpLoggingLevel level, Object? data, {String? logger}) {
    if (logLevel case final wanted? when level.index >= wanted.index) {
      _notify?.call(
        McpJsonRpcNotification('notifications/message', {
          'level': level.name,
          'logger': ?logger,
          'data': data,
        }),
      );
    }
  }

  /// Asks the client's model, as [request] says. A request without a
  /// session to answer in (stateless, 2026-07-28: return an
  /// `McpInputRequiredResult` there), or a client without the `sampling`
  /// capability, is an [McpError]; so is no answer within the server's
  /// `requestTimeout`. Sampling is deprecated in the 2026-07-28 revision
  /// (removed at the earliest in the first revision on or after
  /// 2027-07-28).
  ///
  /// MCP: `sampling/createMessage`. Spring AI (Java):
  /// `McpAsyncServerExchange.createMessage`.
  Future<McpCreateMessageResult> createMessage(
    McpCreateMessageRequest request,
  ) async => McpCreateMessageResult.fromJson(
    await _send(
      'sampling/createMessage',
      request.toJson(),
      clientCapabilities.sampling,
      'sampling',
    ),
  );

  /// Asks the client's user, as [request] says (a form, or with its
  /// `url` mode a page). A client without the capability of the mode is
  /// an [McpError], as for [createMessage].
  ///
  /// MCP: `elicitation/create`. Spring AI (Java):
  /// `McpAsyncServerExchange.createElicitation`.
  Future<McpElicitResult> elicit(McpElicitRequest request) async {
    final url = request.mode == McpElicitRequest.urlMode;
    return McpElicitResult.fromJson(
      await _send(
        'elicitation/create',
        request.toJson(),
        url
            ? clientCapabilities.elicitationUrl
            : clientCapabilities.elicitation,
        url ? 'URL elicitation' : 'elicitation',
      ),
    );
  }

  /// The client's roots. A client without the `roots` capability is an
  /// [McpError], as for [createMessage]. Roots are deprecated in the
  /// 2026-07-28 revision (removed at the earliest in the first revision on
  /// or after 2027-07-28).
  ///
  /// MCP: `roots/list`. Spring AI (Java): `McpAsyncServerExchange.listRoots`.
  Future<List<McpRoot>> listRoots() async {
    final result = await _send(
      'roots/list',
      null,
      clientCapabilities.roots,
      'roots',
    );
    return [
      for (final root in McpJsonFields.objects(result, 'roots'))
        McpRoot.fromJson(root),
    ];
  }

  /// Whether the client still answers.
  ///
  /// MCP: `ping`. Spring AI (Java): `McpAsyncServerExchange.ping`.
  Future<void> ping() async {
    await _send('ping', null, true, 'ping');
  }

  Future<Map<String, Object?>> _send(
    String method,
    Map<String, Object?>? params,
    bool declared,
    String capability,
  ) {
    final request =
        _request ??
        (throw McpError(
          McpError.invalidRequest,
          'The server cannot send $method to this client: the request has '
          'no session to answer in',
        ));
    if (!declared) {
      throw McpError(
        McpError.invalidRequest,
        'Client must be configured with $capability capabilities',
      );
    }
    return request(method, params);
  }
}

/// A tool: its [definition] and the [handler] that runs it with the
/// call's arguments.
///
/// Spring AI (Java): the MCP Java SDK's
/// `McpServerFeatures.AsyncToolSpecification`.
final class McpToolSpecification {
  /// The tool of [definition], run by [handler].
  const McpToolSpecification(
    this.definition,
    this.handler, {
    this.requiredCapabilities = const [],
  });

  /// What the server lists.
  final McpToolDefinition definition;

  /// The client capabilities a 2026-07-28 call needs, or `-32021`.
  final List<McpClientCapability> requiredCapabilities;

  /// Runs the tool: its result, or an `McpInputRequiredResult` that asks
  /// the client for input first. An [McpError] it throws is the client's
  /// error; any other exception becomes a result with `isError`.
  final FutureOr<McpCallToolOutcome> Function(
    McpRequestContext context,
    Map<String, Object?> arguments,
  )
  handler;
}

/// A resource: its [definition] and the [handler] that reads it.
///
/// Spring AI (Java): the MCP Java SDK's
/// `McpServerFeatures.AsyncResourceSpecification`.
final class McpResourceSpecification {
  /// The resource of [definition], read by [handler].
  const McpResourceSpecification(
    this.definition,
    this.handler, {
    this.requiredCapabilities = const [],
    this.ttl = Duration.zero,
    this.cacheScope = McpCacheScope.private,
  });

  /// What the server lists.
  final McpResourceDefinition definition;

  /// The client capabilities a 2026-07-28 read needs, or `-32021`.
  final List<McpClientCapability> requiredCapabilities;

  /// How long a client may keep a 2026-07-28 read (its `ttlMs`).
  final Duration ttl;

  /// Who may keep it (its `cacheScope`).
  final McpCacheScope cacheScope;

  /// Reads the resource: its contents, or an `McpInputRequiredResult`.
  final FutureOr<McpReadResourceOutcome> Function(
    McpRequestContext context,
    String uri,
  )
  handler;
}

/// Resources of a URI template: its [definition] and the [handler] that
/// reads one, with the template's variables.
///
/// Spring AI (Java): the MCP Java SDK's
/// `McpServerFeatures.AsyncResourceTemplateSpecification`.
final class McpResourceTemplateSpecification {
  /// The template of [definition], read by [handler].
  McpResourceTemplateSpecification(
    this.definition,
    this.handler, {
    this.requiredCapabilities = const [],
    this.ttl = Duration.zero,
    this.cacheScope = McpCacheScope.private,
  }) : template = McpUriTemplate(definition.uriTemplate);

  /// What the server lists.
  final McpResourceTemplateDefinition definition;

  /// The client capabilities a 2026-07-28 read needs, or `-32021`.
  final List<McpClientCapability> requiredCapabilities;

  /// How long a client may keep a 2026-07-28 read (its `ttlMs`).
  final Duration ttl;

  /// Who may keep it (its `cacheScope`).
  final McpCacheScope cacheScope;

  /// The template that matches a URI.
  final McpUriTemplate template;

  /// Reads the resource of a URI, with the template's variables by
  /// name: its contents, or an `McpInputRequiredResult`.
  final FutureOr<McpReadResourceOutcome> Function(
    McpRequestContext context,
    String uri,
    Map<String, String> variables,
  )
  handler;
}

/// A prompt: its [definition] and the [handler] that writes it with the
/// given arguments.
///
/// Spring AI (Java): the MCP Java SDK's
/// `McpServerFeatures.AsyncPromptSpecification`.
final class McpPromptSpecification {
  /// The prompt of [definition], written by [handler].
  const McpPromptSpecification(
    this.definition,
    this.handler, {
    this.requiredCapabilities = const [],
  });

  /// What the server lists.
  final McpPromptDefinition definition;

  /// The client capabilities a 2026-07-28 request needs, or `-32021`.
  final List<McpClientCapability> requiredCapabilities;

  /// Writes the prompt: its messages, or an `McpInputRequiredResult`.
  final FutureOr<McpGetPromptOutcome> Function(
    McpRequestContext context,
    Map<String, String> arguments,
  )
  handler;
}

/// What an argument is completed for: a prompt
/// ([McpCompletionReference.prompt]) or a resource template
/// ([McpCompletionReference.resource]).
///
/// MCP: `PromptReference`, `ResourceTemplateReference`.
final class McpCompletionReference {
  /// The prompt [name].
  const McpCompletionReference.prompt(String name)
    : type = promptType,
      key = name;

  /// The resource template [uriTemplate].
  const McpCompletionReference.resource(String uriTemplate)
    : type = resourceType,
      key = uriTemplate;

  /// The reference of [json].
  factory McpCompletionReference.fromJson(Map<String, Object?> json) =>
      switch (json) {
        {'type': promptType, 'name': final String name} =>
          McpCompletionReference.prompt(name),
        {'type': resourceType, 'uri': final String uri} =>
          McpCompletionReference.resource(uri),
        _ => throw const McpError(
          McpError.invalidParams,
          'A completion reference is a ref/prompt or a ref/resource',
        ),
      };

  /// A prompt's.
  static const promptType = 'ref/prompt';

  /// A resource template's.
  static const resourceType = 'ref/resource';

  /// [promptType] or [resourceType].
  final String type;

  /// The prompt's name or the template's URI.
  final String key;

  @override
  bool operator ==(Object other) =>
      other is McpCompletionReference && other.type == type && other.key == key;

  @override
  int get hashCode => Object.hash(type, key);
}

/// What is completed: the argument [name] whose [value] is typed so far,
/// with the [arguments] already given.
///
/// MCP: `CompleteRequestParams`.
final class McpCompleteRequest {
  /// The completion of [name] for [reference].
  const McpCompleteRequest(
    this.reference,
    this.name,
    this.value, {
    this.arguments = const {},
  });

  /// What it completes for.
  final McpCompletionReference reference;

  /// The argument.
  final String name;

  /// What is typed so far.
  final String value;

  /// The other arguments already given.
  final Map<String, String> arguments;
}

/// Completions of a prompt's or a template's arguments: the [reference]
/// and the [handler] that completes them.
///
/// Spring AI (Java): the MCP Java SDK's
/// `McpServerFeatures.AsyncCompletionSpecification`.
final class McpCompletionSpecification {
  /// The completions of [reference] by [handler].
  const McpCompletionSpecification(this.reference, this.handler);

  /// What it completes for.
  final McpCompletionReference reference;

  /// Completes an argument.
  final FutureOr<McpCompleteResult> Function(
    McpRequestContext context,
    McpCompleteRequest request,
  )
  handler;
}

/// A URI template of level 1 (RFC 6570: `{name}` expressions), the
/// templates MCP resources use: it matches a URI and gives its variables.
///
/// Spring AI (Java): the MCP Java SDK's `DefaultMcpUriTemplateManager`.
final class McpUriTemplate {
  /// The template [template].
  McpUriTemplate(this.template) {
    final variables = <String>[];
    final pattern = StringBuffer('^');
    var at = 0;
    for (final match in _expression.allMatches(template)) {
      pattern.write(RegExp.escape(template.substring(at, match.start)));
      variables.add(match[1]!);
      pattern.write('([^/]+)');
      at = match.end;
    }
    pattern
      ..write(RegExp.escape(template.substring(at)))
      ..write(r'$');
    _variables = variables;
    _pattern = RegExp('$pattern');
  }

  static final _expression = RegExp(r'\{([A-Za-z0-9_.]+)\}');

  /// The template.
  final String template;

  late final List<String> _variables;
  late final RegExp _pattern;

  /// The variables' names, in order.
  List<String> get variables => List.unmodifiable(_variables);

  /// The variables of [uri] (decoded), or `null` when it does not match.
  ///
  /// A variable is one path segment: [uri] does not match when one decodes
  /// to a value with a `/` or a `\`, to `.` or `..` (so a handler that
  /// reads a file of a variable stays in its directory), or has an escape
  /// that is no UTF-8.
  Map<String, String>? match(String uri) {
    final match = _pattern.firstMatch(uri);
    if (match == null) {
      return null;
    }
    final variables = <String, String>{};
    for (final (i, name) in _variables.indexed) {
      final value = _segment(match[i + 1]!);
      if (value == null) {
        return null;
      }
      variables[name] = value;
    }
    return variables;
  }

  // The decoded value of one path segment, or null when it is none.
  static String? _segment(String encoded) {
    final String value;
    try {
      value = Uri.decodeComponent(encoded);
    } on ArgumentError {
      return null;
    } on FormatException {
      return null;
    }
    if (value == '.' ||
        value == '..' ||
        value.contains('/') ||
        value.contains(r'\')) {
      return null;
    }
    return value;
  }
}
