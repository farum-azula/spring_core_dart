import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_client_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_input_required.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_fields.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';

/// The revision an MCP client connection speaks.
///
/// Spring AI (Java): `McpClientCommonProperties.Protocol`.
enum McpClientProtocol {
  /// The revisions up to 2025-11-25: `initialize`, then requests in a
  /// session.
  legacy,

  /// The 2026-07-28 revision: no handshake and no session, each request
  /// naming its version and the client's capabilities in `_meta`.
  modern,
}

/// How many clients serve a connection of the 2026-07-28 revision, and so
/// whose tool listing a client keeps. A legacy connection has one client,
/// always.
///
/// Spring AI (Java): `McpClientModernProperties.ClientScope`.
enum McpClientScope {
  /// A new client each time the connection's tools are resolved, which a
  /// `ChatClient` does once for each request: the client customizers run
  /// for each one, in the request's zone, and a `private` listing is
  /// never kept, so a caller never gets another's.
  perRequest,

  /// One client for every request, made at startup: it keeps the server's
  /// listing as long as the server allows, a `private` one too. For an
  /// application that calls the server under one identity.
  shared,

  /// The application's `McpModernClientScope` bean picks the client of
  /// each request (one for each user, say); the startup fails without
  /// one.
  custom,
}

/// A server's tools as one listing gave them, with how long it may be
/// kept ([ttl]) and by whom ([cacheScope]).
///
/// MCP: `ListToolsResult` with its cache hints (2026-07-28).
final class McpToolListing {
  /// The listing of [tools].
  McpToolListing(
    List<McpToolDefinition> tools, {
    this.ttl = Duration.zero,
    this.cacheScope = McpCacheScope.private,
  }) : tools = List.unmodifiable(tools);

  /// The tools.
  final List<McpToolDefinition> tools;

  /// How long it may be kept; zero for not at all.
  final Duration ttl;

  /// Who may keep it: the client that asked (`private`) or every one.
  final McpCacheScope cacheScope;
}

/// Answers a server's `sampling/createMessage`: asks the client's model.
///
/// Spring AI (Java): the sampling handler of the MCP Java SDK's
/// `McpClient.AsyncSpec`.
typedef McpSamplingHandler = FutureOr<McpCreateMessageResult> Function(
  McpCreateMessageRequest request,
);

/// Answers a server's `elicitation/create`: asks the client's user.
///
/// Spring AI (Java): the elicitation handler of the MCP Java SDK's
/// `McpClient.AsyncSpec`.
typedef McpElicitationHandler = FutureOr<McpElicitResult> Function(
  McpElicitRequest request,
);

/// Gets what a server tells its client: a log message, a progress, a
/// list that changed.
///
/// Spring AI (Java): the consumers of the MCP Java SDK's
/// `McpClient.AsyncSpec` (`loggingConsumer`, `progressConsumer`,
/// `toolsChangeConsumer`, ...).
typedef McpClientConsumer<T> = FutureOr<void> Function(T value);

/// A client of one MCP server, named [name] (its connection): it
/// initializes the connection, lists and calls the server's tools, reads
/// its resources, gets its prompts and completes their arguments.
///
/// The server's own notifications (a list changed, a log message, a
/// resource updated) are on [notifications] and reach the consumers
/// given ([loggingConsumers], [progressConsumers], [toolsChangeConsumers],
/// [resourcesChangeConsumers], [promptsChangeConsumers]; a changed list
/// is listed again for them). Its requests are answered as the client
/// offers: `ping` always, `roots/list` with [roots] (when given),
/// `sampling/createMessage` by [sampling] and `elicitation/create` by
/// [elicitation] (when given); any other is refused. Only the revisions
/// before 2026-07-28 send such requests.
///
/// The 2026-07-28 revision ([McpClientProtocol.modern]) has no handshake:
/// a request goes out without one (`server/discover` only on
/// [initialize]), and the server asks for input in the answer of a tool
/// call, a read or a prompt (an input-required result, a multi round-trip
/// request): the client fulfils its input requests with the same handlers
/// (elicitation; sampling and roots, which that revision deprecates) and
/// asks again with the answers and the server's state, as it came, at
/// most [maxInputRounds] times; an input request it has no handler for
/// fails the call. Each round waits [requestTimeout] at most.
///
/// ```dart
/// Future<McpCallToolResult> findBook(HttpTransport http) async {
///   final client = McpClient(
///     'books',
///     McpStreamableHttpClientTransport(
///       Uri.parse('http://localhost:8080/mcp'),
///       http,
///     ),
///     clientInfo: const McpImplementation(name: 'shop', version: '1.0.0'),
///     roots: [const McpRoot('file:///srv/books', name: 'books')],
///   );
///   try {
///     await client.initialize();
///     return await client.callTool('find_book', {'isbn': '9780141439518'});
///   } finally {
///     await client.close();
///   }
/// }
/// ```
///
/// Spring AI (Java): the MCP Java SDK's `McpAsyncClient` (and the modern
/// connection).
final class McpClient {
  /// The client of the connection [name] on [transport].
  McpClient(
    this.name,
    this.transport, {
    required this.clientInfo,
    this.protocol = McpClientProtocol.legacy,
    McpClientCapabilities capabilities = const McpClientCapabilities(),
    this.requestTimeout = const Duration(seconds: 20),
    this.callTimeout,
    this.maxPages = defaultMaxPages,
    this.maxInputRounds = defaultMaxInputRounds,
    List<McpRoot>? roots,
    this.rootChangeNotification = true,
    this.sampling,
    this.elicitation,
    this.loggingConsumers = const [],
    this.progressConsumers = const [],
    this.toolsChangeConsumers = const [],
    this.resourcesChangeConsumers = const [],
    this.promptsChangeConsumers = const [],
  }) : _baseCapabilities = capabilities,
       _roots = roots == null ? null : [...roots];

  static const _log = SpringLog('spring.ai.mcp.client');

  /// The most pages of a list read by default.
  static const defaultMaxPages = 1000;

  /// The most retries with input of one request by default: 10, as the
  /// MCP Java SDK's `McpClient.DEFAULT_MAX_INPUT_ROUNDS`.
  static const defaultMaxInputRounds = 10;

  /// The connection's name, such as `books`.
  final String name;

  /// How it reaches the server.
  final McpClientTransport transport;

  /// Who the client is.
  final McpImplementation clientInfo;

  /// The revision it speaks.
  final McpClientProtocol protocol;

  /// How long a request may wait for its answer, and a notification or
  /// an answer to the server, or the end of the session, for the server
  /// to take it.
  final Duration requestTimeout;

  /// How long a whole tool call may take (a session initialized again on
  /// the way included), or `null` for [requestTimeout] per request only.
  final Duration? callTimeout;

  /// The most pages of one list (`tools/list`, ...) read: a server that
  /// gives more, or the same `nextCursor` twice, fails the list with an
  /// [McpError].
  final int maxPages;

  /// The most times a 2026-07-28 request is asked again with input: a
  /// server that asks for more fails it with an [McpError].
  final int maxInputRounds;

  /// Whether a change of [roots] is told to the server
  /// (`notifications/roots/list_changed`), and the roots capability says
  /// `listChanged`.
  final bool rootChangeNotification;

  /// Answers the server's sampling requests, or `null` to refuse them.
  final McpSamplingHandler? sampling;

  /// Answers the server's elicitation requests, or `null` to refuse them.
  final McpElicitationHandler? elicitation;

  /// Get the server's log messages.
  final List<McpClientConsumer<McpLoggingMessage>> loggingConsumers;

  /// Get the progress of the client's requests; with one, every tool call
  /// asks for its progress.
  final List<McpClientConsumer<McpProgressNotification>> progressConsumers;

  /// Get the server's tools each time they change.
  final List<McpClientConsumer<List<McpToolDefinition>>> toolsChangeConsumers;

  /// Get the server's resources each time they change.
  final List<McpClientConsumer<List<McpResourceDefinition>>>
  resourcesChangeConsumers;

  /// Get the server's prompts each time they change.
  final List<McpClientConsumer<List<McpPromptDefinition>>>
  promptsChangeConsumers;

  final McpClientCapabilities _baseCapabilities;
  final List<McpRoot>? _roots;

  /// Who the server is, once initialized.
  McpImplementation? serverInfo;

  /// What the server offers, once initialized.
  McpServerCapabilities? serverCapabilities;

  /// The revision agreed, once initialized.
  String? protocolVersion;

  /// How the server asks to be used, or `null`.
  String? instructions;

  /// The least severe level of the server's log messages the client
  /// asked for ([setLoggingLevel]), or `null` for none.
  McpLoggingLevel? loggingLevel;

  final _notifications = StreamController<McpJsonRpcNotification>.broadcast();
  var _nextId = 1;
  var _started = false;
  var _closed = false;
  Future<void>? _starting;
  Future<void>? _initializing;

  /// What the client offers: the capabilities given, the roots (when it
  /// has them), sampling and elicitation (when it has their handlers).
  McpClientCapabilities get capabilities {
    final base = _baseCapabilities.json;
    return McpClientCapabilities({
      ...base,
      if (_roots != null)
        'roots': {
          ...?(base['roots'] as Map<String, Object?>?),
          if (rootChangeNotification) 'listChanged': true,
        },
      if (sampling != null) 'sampling': base['sampling'] ?? const {},
      if (elicitation != null) 'elicitation': base['elicitation'] ?? const {},
    });
  }

  /// The roots the client offers, or `null` when it offers none.
  List<McpRoot>? get roots => _roots == null ? null : List.unmodifiable(_roots);

  /// The server's own notifications.
  Stream<McpJsonRpcNotification> get notifications => _notifications.stream;

  /// Whether the connection is initialized.
  bool get isInitialized => protocolVersion != null;

  /// Whether the client is closed: it refuses every request and drops
  /// what its server still sends.
  bool get isClosed => _closed;

  /// Initializes the connection once (again after the session ended):
  /// `initialize` and `notifications/initialized`, or, for
  /// [McpClientProtocol.modern], `server/discover` (which a request does
  /// not need: only this asks for it); then a listening transport opens
  /// its stream. A closed client throws an [McpError].
  Future<void> initialize() {
    if (_closed) {
      return Future.error(_closedError());
    }
    return _initializing ??= _initialize().then(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        _initializing = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

  McpError _closedError() =>
      McpError(McpError.internalError, "The MCP client '$name' is closed");

  // Starts the transport once (again after a start that failed).
  Future<void> _start() => _starting ??= _startTransport().then(
    (_) {},
    onError: (Object error, StackTrace stackTrace) {
      _starting = null;
      Error.throwWithStackTrace(error, stackTrace);
    },
  );

  Future<void> _startTransport() async {
    if (_started) {
      return;
    }
    await transport.start(_received);
    if (_closed) {
      // Closed while the transport started (a process launched in the
      // meantime): end it again, so nothing is left running.
      await transport
          .close(timeout: requestTimeout)
          .timeout(requestTimeout + _closeGrace)
          .catchError((Object _) {});
      throw _closedError();
    }
    _started = true;
  }

  Future<void> _initialize() async {
    await _start();
    final Map<String, Object?> result;
    if (protocol == McpClientProtocol.modern) {
      result = await _request('server/discover', {'_meta': _meta()});
      final versions = McpJsonFields.strings(result, 'supportedVersions');
      if (!versions.contains(McpProtocolVersions.v2026_07_28)) {
        throw McpError(
          McpError.unsupportedProtocolVersion,
          'The MCP server $name speaks $versions, not '
          '${McpProtocolVersions.v2026_07_28}',
        );
      }
      protocolVersion = McpProtocolVersions.v2026_07_28;
      serverInfo = switch (McpJsonFields.object(
        McpJsonFields.object(result, '_meta') ?? const {},
        'io.modelcontextprotocol/serverInfo',
      )) {
        final info? => McpImplementation.fromJson(info),
        null => null,
      };
    } else {
      result = await _request('initialize', {
        'protocolVersion': McpProtocolVersions.initialized.first,
        'capabilities': capabilities.toJson(),
        'clientInfo': clientInfo.toJson(),
      });
      final version = result['protocolVersion'];
      if (version is! String ||
          !McpProtocolVersions.initialized.contains(version)) {
        throw McpError(
          McpError.unsupportedProtocolVersion,
          'The MCP server $name answered with the revision $version',
        );
      }
      protocolVersion = version;
      if (transport case final McpStreamableHttpClientTransport http) {
        http.protocolVersion = version;
      }
      serverInfo = switch (McpJsonFields.object(result, 'serverInfo')) {
        final info? => McpImplementation.fromJson(info),
        null => null,
      };
      await _send(const McpJsonRpcNotification('notifications/initialized'));
    }
    serverCapabilities = McpServerCapabilities.fromJson(
      McpJsonFields.object(result, 'capabilities') ?? const {},
    );
    instructions = McpJsonFields.string(result, 'instructions');
    if (transport case final McpStreamableHttpClientTransport http) {
      unawaited(http.startListening(_meta()));
    }
  }

  /// The server's tools, every page.
  Future<List<McpToolDefinition>> listTools() async =>
      (await listToolListing()).tools;

  /// The server's tools, every page, with how long the listing may be kept
  /// and by whom, as a 2026-07-28 server says (`ttlMs`, `cacheScope`): the
  /// shortest time of its pages, public only when every page is; a listing
  /// of an earlier revision may not be kept.
  ///
  /// Spring AI (Java): the MCP Java SDK's `ToolsPage` (`ttlMs`,
  /// `cacheScope`) of the modern client's listing.
  Future<McpToolListing> listToolListing() async {
    final listing = await _listing('tools/list', 'tools');
    return McpToolListing(
      [for (final tool in listing.items) McpToolDefinition.fromJson(tool)],
      ttl: listing.ttl,
      cacheScope: listing.scope,
    );
  }

  /// Calls the tool [name] with [arguments]; its progress reaches
  /// [onProgress] and the [progressConsumers]. Each request of the call
  /// waits [requestTimeout] at most (a progress does not extend it: a
  /// slow tool needs a longer one), and the whole call [callTimeout] when
  /// it is set; either fails it with a [TimeoutException] that names the
  /// server and the tool or method.
  Future<McpCallToolResult> callTool(
    String name,
    Map<String, Object?> arguments, {
    Map<String, Object?>? meta,
    void Function(num progress, num? total, String? message)? onProgress,
  }) {
    final call = _callTool(name, arguments, meta, onProgress);
    final timeout = callTimeout;
    return timeout == null
        ? call
        : call.timeout(
            timeout,
            onTimeout: () => throw TimeoutException(
              "The MCP server '${this.name}' did not finish the tool call "
              '$name (call-timeout)',
              timeout,
            ),
          );
  }

  Future<McpCallToolResult> _callTool(
    String name,
    Map<String, Object?> arguments,
    Map<String, Object?>? meta,
    void Function(num progress, num? total, String? message)? onProgress,
  ) async {
    final token = onProgress == null && progressConsumers.isEmpty
        ? null
        : 'progress-$_nextId';
    StreamSubscription<McpProgressNotification>? progress;
    if (onProgress != null) {
      progress = notifications
          .where(
            (n) =>
                n.method == 'notifications/progress' &&
                n.params?['progressToken'] == token,
          )
          .map((n) => McpProgressNotification.fromJson(n.params!))
          .listen((n) {
            try {
              onProgress(n.progress, n.total, n.message);
            } on Object catch (error) {
              _log.warning(
                "A progress handler of the MCP client '$name' failed: $error",
              );
            }
          });
    }
    try {
      return McpCallToolResult.fromJson(
        await _withInput('tools/call', {
          'name': name,
          'arguments': arguments,
          '_meta': {...?meta, 'progressToken': ?token, ..._meta()},
        }),
      );
    } finally {
      await progress?.cancel();
    }
  }

  /// The server's resources, every page.
  Future<List<McpResourceDefinition>> listResources() async => [
    for (final resource in await _pages('resources/list', 'resources'))
      McpResourceDefinition.fromJson(resource),
  ];

  /// The server's resource templates, every page.
  Future<List<McpResourceTemplateDefinition>> listResourceTemplates() async => [
    for (final template in await _pages(
      'resources/templates/list',
      'resourceTemplates',
    ))
      McpResourceTemplateDefinition.fromJson(template),
  ];

  /// What the resource [uri] holds.
  Future<McpReadResourceResult> readResource(String uri) async =>
      McpReadResourceResult.fromJson(
        await _withInput('resources/read', {'uri': uri, '_meta': _meta()}),
      );

  /// The server's prompts, every page.
  Future<List<McpPromptDefinition>> listPrompts() async => [
    for (final prompt in await _pages('prompts/list', 'prompts'))
      McpPromptDefinition.fromJson(prompt),
  ];

  /// The prompt [name] with [arguments].
  Future<McpGetPromptResult> getPrompt(
    String name, [
    Map<String, String> arguments = const {},
  ]) async => McpGetPromptResult.fromJson(
    await _withInput('prompts/get', {
      'name': name,
      'arguments': arguments,
      '_meta': _meta(),
    }),
  );

  /// The values the argument [argument] of the prompt [prompt] may take,
  /// [value] typed so far.
  Future<McpCompleteResult> completePrompt(
    String prompt,
    String argument,
    String value,
  ) async => McpCompleteResult.fromJson(
    await _request('completion/complete', {
      'ref': {'type': 'ref/prompt', 'name': prompt},
      'argument': {'name': argument, 'value': value},
      '_meta': _meta(),
    }),
  );

  /// Asks the server for its log messages of [level] and more severe:
  /// `logging/setLevel`, or, with [McpClientProtocol.modern], the level in
  /// the `_meta` of every request.
  ///
  /// Spring AI (Java): `McpAsyncClient.setLoggingLevel`.
  Future<void> setLoggingLevel(McpLoggingLevel level) async {
    if (protocol == McpClientProtocol.legacy) {
      await _request('logging/setLevel', {'level': level.name});
    }
    loggingLevel = level;
  }

  /// Adds [root] to the roots (or replaces the one of its URI) and tells
  /// the server, with [rootChangeNotification]. A client that offers no
  /// roots throws a [StateError].
  ///
  /// Spring AI (Java): `McpAsyncClient.addRoot`.
  Future<void> addRoot(McpRoot root) async {
    (_roots ?? (throw StateError('The MCP client $name offers no roots')))
      ..removeWhere((r) => r.uri == root.uri)
      ..add(root);
    await _rootsChanged();
  }

  /// Removes the root [uri] and tells the server, with
  /// [rootChangeNotification]; nothing when it is not a root.
  ///
  /// Spring AI (Java): `McpAsyncClient.removeRoot`.
  Future<void> removeRoot(String uri) async {
    final roots = _roots;
    if (roots == null || !roots.any((r) => r.uri == uri)) {
      return;
    }
    roots.removeWhere((r) => r.uri == uri);
    await _rootsChanged();
  }

  Future<void> _rootsChanged() async {
    if (rootChangeNotification &&
        isInitialized &&
        protocol == McpClientProtocol.legacy) {
      await _send(
        const McpJsonRpcNotification('notifications/roots/list_changed'),
      );
    }
  }

  /// Ends the connection, waiting at most [requestTimeout] for the server
  /// to take the end of its session. The requests on their way fail, and
  /// so does every later one; what the server still sends is dropped.
  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    try {
      await transport
          .close(timeout: requestTimeout)
          .timeout(requestTimeout + _closeGrace);
    } on TimeoutException {
      // A server that does not take the end of its session is left.
    } finally {
      protocolVersion = null;
      _initializing = null;
      // Not awaited: a broadcast controller's close waits for every
      // listener to take its end, and a paused listener (or one closing
      // the client from its own loop over the notifications) never does.
      unawaited(_notifications.close());
    }
  }

  // How much longer than requestTimeout close waits for a transport that
  // is past its own timeout, stopping what it was reading.
  static const _closeGrace = Duration(milliseconds: 100);

  // Sends [message], waiting at most requestTimeout for the server to take
  // it.
  Future<void> _send(McpJsonRpcMessage message) {
    if (_closed) {
      return Future.error(_closedError());
    }
    return transport
        .send(message, timeout: requestTimeout)
        .timeout(requestTimeout + _closeGrace);
  }

  Future<List<Map<String, Object?>>> _pages(String method, String key) async =>
      (await _listing(method, key)).items;

  // Every page of a list, until a page without a nextCursor: a cursor seen
  // before, one that is no string, or more than maxPages pages fail it.
  // With how long it may be kept (the shortest ttlMs of its pages, 0 when
  // one has none) and by whom (public only when every page says so).
  Future<
    ({List<Map<String, Object?>> items, Duration ttl, McpCacheScope scope})
  >
  _listing(String method, String key) async {
    final items = <Map<String, Object?>>[];
    final cursors = <String>{};
    var ttl = -1;
    var public = true;
    String? cursor;
    for (var page = 1; ; page++) {
      final result = await _request(method, {
        'cursor': ?cursor,
        '_meta': _meta(),
      });
      items.addAll(McpJsonFields.objects(result, key));
      final pageTtl = switch (result['ttlMs']) {
        final int millis when millis > 0 => millis,
        _ => 0,
      };
      ttl = ttl < 0 || pageTtl < ttl ? pageTtl : ttl;
      public = public && result['cacheScope'] == McpCacheScope.public.name;
      switch (result['nextCursor']) {
        case null:
          return (
            items: items,
            ttl: Duration(milliseconds: ttl),
            scope: public ? McpCacheScope.public : McpCacheScope.private,
          );
        case final String next when !cursors.add(next):
          throw McpError(
            McpError.internalError,
            "The MCP server '$name' repeated the cursor '$next' of $method",
          );
        case String() when page >= maxPages:
          throw McpError(
            McpError.internalError,
            "The MCP server '$name' gave more than $maxPages pages of "
            '$method',
          );
        case final String next:
          cursor = next;
        case final other:
          throw McpError(
            McpError.internalError,
            "The MCP server '$name' gave a cursor of $method that is no "
            'string: $other',
          );
      }
    }
  }

  // The 2026-07-28 request _meta: the version, the client and its
  // capabilities; nothing for the earlier revisions.
  Map<String, Object?> _meta() => protocol == McpClientProtocol.modern
      ? {
          'io.modelcontextprotocol/protocolVersion':
              McpProtocolVersions.v2026_07_28,
          'io.modelcontextprotocol/clientInfo': clientInfo.toJson(),
          'io.modelcontextprotocol/clientCapabilities': capabilities.toJson(),
          'io.modelcontextprotocol/logLevel': ?loggingLevel?.name,
        }
      : const {};

  // The result of [method], a multi round-trip request of 2026-07-28: an
  // input-required answer has its input requests fulfilled by the
  // client's handlers (all of them checked before any runs, then run
  // together) and is asked again with their answers and the server's
  // requestState as it came, with a new id, until the result is complete
  // or maxInputRounds retries have passed; a retry the server asks for
  // with its state only waits a little first (50 ms, doubled up to
  // 250 ms). Each round waits requestTimeout at most.
  //
  // Spring AI (Java): the MCP Java SDK's `MultiRoundTripRequest`.
  Future<Map<String, Object?>> _withInput(
    String method,
    Map<String, Object?> params,
  ) async {
    var round = params;
    var stateOnly = 0;
    for (var retries = 0; ; retries++) {
      final result = await _request(method, round, inputRequired: true);
      if (result['resultType'] != McpInputRequiredResult.resultType) {
        return result;
      }
      if (retries == maxInputRounds) {
        throw McpError(
          McpError.internalError,
          "The MCP server '$name' still required input for $method after "
          '$maxInputRounds rounds',
        );
      }
      final inputRequired = McpInputRequiredResult.fromJson(result);
      final responses = await _respond(method, inputRequired.inputRequests);
      if (inputRequired.inputRequests.isEmpty) {
        stateOnly++;
        await Future<void>.delayed(_backoff(stateOnly));
      } else {
        stateOnly = 0;
      }
      round = {
        ...params,
        if (responses.isNotEmpty) 'inputResponses': responses,
        'requestState': ?inputRequired.requestState,
      };
    }
  }

  // The wait before the n-th retry in a row the server asked for with its
  // state only: 50 ms, doubled, 250 ms at most.
  static Duration _backoff(int n) {
    final millis = 50 * (1 << (n - 1).clamp(0, 10));
    return Duration(milliseconds: millis > 250 ? 250 : millis);
  }

  // The answers of the client's handlers to [requests], by their keys: an
  // elicitation by [elicitation], a sampling by [sampling], the roots by
  // [roots]; a request the client has no handler for fails the call
  // before any handler runs (the client did not declare it), and so does
  // a handler that fails.
  Future<Map<String, Object?>> _respond(
    String method,
    Map<String, McpInputRequest> requests,
  ) async {
    final pending = <String, Future<Map<String, Object?>> Function()>{};
    for (final MapEntry(:key, value: request) in requests.entries) {
      final elicit = elicitation;
      final sample = sampling;
      final roots = _roots;
      pending[key] = switch (request.method) {
        McpInputRequest.elicitMethod when elicit != null =>
          () async => (await elicit(request.elicitRequest!)).toJson(),
        McpInputRequest.createMessageMethod when sample != null =>
          () async => (await sample(request.createMessageRequest!)).toJson(),
        McpInputRequest.listRootsMethod when roots != null => () async => {
          'roots': [for (final root in roots) root.toJson()],
        },
        final other => throw McpError(
          McpError.invalidRequest,
          "The MCP server '$name' asked for $other (the input request "
          "'$key' of $method), which this client has no handler for",
        ),
      };
    }
    final keys = pending.keys.toList();
    final answers = await Future.wait([
      for (final key in keys) pending[key]!(),
    ]);
    return {for (final (i, key) in keys.indexed) key: answers[i]};
  }

  Future<Map<String, Object?>> _request(
    String method,
    Map<String, Object?> params, {
    bool again = true,
    bool inputRequired = false,
  }) async {
    if (_closed) {
      throw _closedError();
    }
    if (protocol == McpClientProtocol.modern) {
      // No handshake: the transport started, nothing asked of the server.
      await _start();
    } else if (method != 'initialize') {
      await initialize();
    }
    final cleaned = {
      for (final MapEntry(:key, :value) in params.entries)
        if (!(key == '_meta' && value is Map && value.isEmpty)) key: value,
    };
    final McpJsonRpcMessage answer;
    try {
      answer = await transport.request(
        McpJsonRpcRequest(_nextId++, method, cleaned),
        timeout: requestTimeout,
      );
    } on McpSessionExpiredException {
      if (!again) {
        rethrow;
      }
      protocolVersion = null;
      _initializing = null;
      return await _request(
        method,
        params,
        again: false,
        inputRequired: inputRequired,
      );
    }
    switch (answer) {
      case McpJsonRpcErrorResponse(:final error):
        throw error;
      case McpJsonRpcResponse(:final result):
        switch (result['resultType']) {
          case null || 'complete':
            return result;
          case McpInputRequiredResult.resultType
              when inputRequired && protocol == McpClientProtocol.modern:
            return result;
          case McpInputRequiredResult.resultType:
            throw McpError(
              McpError.internalError,
              "The MCP server '$name' answered $method with input_required, "
              'which only a 2026-07-28 tools/call, resources/read or '
              'prompts/get may',
            );
          case final other:
            throw McpError(
              McpError.internalError,
              "The MCP server '$name' answered $method with the resultType "
              '$other, which this client does not know',
            );
        }
      default:
        throw McpError(McpError.internalError, 'No answer to $method');
    }
  }

  void _received(McpJsonRpcMessage message) {
    if (_closed) {
      return;
    }
    switch (message) {
      case final McpJsonRpcNotification notification:
        if (!_notifications.isClosed) {
          _notifications.add(notification);
        }
        try {
          _consume(notification);
        } on Object catch (error) {
          _log.warning(
            "The MCP client '$name' could not read ${notification.method}: "
            '$error',
          );
        }
      case final McpJsonRpcRequest request:
        unawaited(_answer(request));
      case McpJsonRpcResponse() || McpJsonRpcErrorResponse():
        break;
    }
  }

  Future<void> _answer(McpJsonRpcRequest request) async {
    McpJsonRpcMessage answer;
    try {
      answer = McpJsonRpcResponse(request.id, await _handle(request));
    } on McpError catch (error) {
      answer = McpJsonRpcErrorResponse(request.id, error);
    } on Object catch (error) {
      _log.warning(
        "The MCP client '$name' failed to answer ${request.method}: $error",
      );
      answer = McpJsonRpcErrorResponse(
        request.id,
        McpError(McpError.internalError, '$error'),
      );
    }
    try {
      await _send(answer);
    } on Object catch (error) {
      if (!_closed) {
        _log.warning(
          "The MCP client '$name' could not answer ${request.method}: $error",
        );
      }
    }
  }

  Future<Map<String, Object?>> _handle(McpJsonRpcRequest request) async {
    final params = request.params ?? const <String, Object?>{};
    switch (request.method) {
      case 'ping':
        return const {};
      case 'roots/list' when _roots != null:
        return {
          'roots': [for (final root in _roots) root.toJson()],
        };
      case 'sampling/createMessage' when sampling != null:
        return (await sampling!(
          McpCreateMessageRequest.fromJson(params),
        )).toJson();
      case 'elicitation/create' when elicitation != null:
        return (await elicitation!(McpElicitRequest.fromJson(params))).toJson();
      case final method:
        throw McpError(McpError.methodNotFound, 'Method not found: $method');
    }
  }

  void _consume(McpJsonRpcNotification notification) {
    final params = notification.params ?? const <String, Object?>{};
    switch (notification.method) {
      case 'notifications/message' when loggingConsumers.isNotEmpty:
        _each(loggingConsumers, McpLoggingMessage.fromJson(params));
      case 'notifications/progress' when progressConsumers.isNotEmpty:
        _each(progressConsumers, McpProgressNotification.fromJson(params));
      case 'notifications/tools/list_changed'
          when toolsChangeConsumers.isNotEmpty:
        _relist(listTools, toolsChangeConsumers);
      case 'notifications/resources/list_changed'
          when resourcesChangeConsumers.isNotEmpty:
        _relist(listResources, resourcesChangeConsumers);
      case 'notifications/prompts/list_changed'
          when promptsChangeConsumers.isNotEmpty:
        _relist(listPrompts, promptsChangeConsumers);
    }
  }

  void _relist<T>(
    Future<List<T>> Function() list,
    List<McpClientConsumer<List<T>>> consumers,
  ) => unawaited(
    list().then(
      (items) {
        if (!_closed) {
          _each(consumers, List<T>.unmodifiable(items));
        }
      },
      onError: (Object error) {
        if (!_closed) {
          _log.warning(
            "The MCP client '$name' did not list what changed: $error",
          );
        }
      },
    ),
  );

  void _each<T>(List<McpClientConsumer<T>> consumers, T value) {
    for (final consumer in consumers) {
      unawaited(
        Future.sync(() => consumer(value)).catchError(
          (Object error) => _log.warning(
            "A consumer of the MCP client '$name' failed: $error",
          ),
        ),
      );
    }
  }
}
