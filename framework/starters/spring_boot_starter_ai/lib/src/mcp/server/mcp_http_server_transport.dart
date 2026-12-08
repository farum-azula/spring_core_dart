import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_header_values.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart'
    show randomUuid;
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// How an MCP server answers over HTTP.
///
/// Spring AI (Java): `McpServerProperties.ServerProtocol` (without `SSE`,
/// the HTTP+SSE transport deprecated in every revision since 2025-03-26).
enum McpHttpProtocol {
  /// Streamable HTTP with sessions (`Mcp-Session-Id`): `initialize`, a
  /// `GET` stream of the server's notifications, `DELETE` to end a
  /// session. The revisions 2025-03-26 to 2025-11-25.
  streamable,

  /// Streamable HTTP without sessions: every request stands alone, only
  /// `POST`.
  stateless,

  /// The 2026-07-28 revision: no sessions, `server/discover`, the
  /// `Mcp-Method`, `Mcp-Name` and `Mcp-Param-<name>` headers checked
  /// against the body, `subscriptions/listen` for the server's
  /// notifications.
  modern,
}

/// The HTTP transport of an MCP server: the `POST` (and, with sessions,
/// `GET` and `DELETE`) requests of [endpoint], answered as [protocol]
/// says. A request is answered with JSON, or, when the client accepts
/// `text/event-stream`, with a stream of its progress and log messages
/// and then its answer.
///
/// It is a [HandlerMapping], so the web starter serves it when the
/// application has the web starter; the AI starter itself has no server.
///
/// A browser's request (it has an `Origin` header) is refused unless its
/// origin is one of [allowedOrigins], against DNS rebinding. A body over
/// [maxRequestSize] bytes is refused; sessions are at most [maxSessions]
/// (`503`), at most [maxSessionsPerClient] of one client (`429`), and one
/// unused for [sessionIdleTimeout] ends. A session has at most
/// [maxStreamsPerSession] `GET` streams open (`409`); the
/// `subscriptions/listen` streams are at most [maxListenStreams] (`503`),
/// at most [maxListenStreamsPerClient] of one client (`429`); a session or
/// a listen stream has at most the server's `maxResourceSubscriptions`
/// resources. A client is its address, an IPv6 one its `/64` (the block a
/// host gets, whose addresses it may rotate through), an IPv4-mapped IPv6
/// one its IPv4 address.
///
/// A session belongs to the user who opened it (the request's principal,
/// set by the security chain when the application has one): a request
/// with its id from another user, or from none, is answered `404` as for
/// an unknown session, so a session id that leaks does not let someone
/// else use the session.
///
/// In a session, the server's requests to the client (sampling,
/// elicitation, roots) go on the stream of the request that makes them,
/// those of no request (the roots of a client that said they changed) on
/// the session's `GET` streams; the client posts its answers.
///
/// The sessions ([McpHttpProtocol.streamable]) and the
/// `subscriptions/listen` streams ([McpHttpProtocol.modern]) are kept in
/// the memory of the isolate, so with a pool of server isolates
/// (`server.isolates.count`) a session opened in one is unknown to the
/// others, and a notification raised in one reaches only its own streams:
/// the pool names them in its warning ([IsolateLocalState]).
/// [McpHttpProtocol.stateless] keeps nothing.
///
/// Spring AI (Java): the MCP Java SDK's
/// `WebMvcStreamableServerTransportProvider`,
/// `WebMvcStatelessServerTransport` and its modern transport
/// (`spring.ai.mcp.server.protocol`).
final class McpHttpServerTransport
    implements HandlerMapping, IsolateLocalState {
  /// The transport of [server] on [endpoint].
  McpHttpServerTransport(
    this.server, {
    this.endpoint = '/mcp',
    this.protocol = McpHttpProtocol.streamable,
    AllowedOrigins? allowedOrigins,
    this.maxRequestSize = 16 * 1024 * 1024,
    this.maxSessions = 1000,
    this.maxSessionsPerClient = 100,
    this.maxStreamsPerSession = 2,
    this.maxListenStreamsPerClient = 16,
    this.maxListenStreams = 1000,
    this.sessionIdleTimeout = const Duration(minutes: 30),
    this.keepAliveInterval,
    this.disallowDelete = false,
    this.subscriptions = true,
  }) : allowedOrigins = allowedOrigins ?? AllowedOrigins();

  /// The header of a session's id.
  static const sessionIdHeader = 'mcp-session-id';

  /// The header of the revision a client speaks (2025-06-18 and later).
  static const protocolVersionHeader = 'mcp-protocol-version';

  /// The header of a request's method (2026-07-28).
  static const methodHeader = 'mcp-method';

  /// The header of the tool, prompt or resource a request names
  /// (2026-07-28).
  static const nameHeader = 'mcp-name';

  /// The start of the headers that repeat a tool call's arguments
  /// (`Mcp-Param-<name>`, 2026-07-28).
  static const paramHeaderPrefix = 'mcp-param-';

  /// The server it serves.
  final McpServer server;

  /// The path it answers.
  final String endpoint;

  /// How it answers.
  final McpHttpProtocol protocol;

  /// The browser origins it takes requests from; none by default.
  final AllowedOrigins allowedOrigins;

  /// The largest body it reads, in bytes.
  final int maxRequestSize;

  /// The most sessions at once ([McpHttpProtocol.streamable]).
  final int maxSessions;

  /// The most sessions of one client at once
  /// ([McpHttpProtocol.streamable]).
  final int maxSessionsPerClient;

  /// The most `GET` streams of one session at once
  /// ([McpHttpProtocol.streamable]).
  final int maxStreamsPerSession;

  /// The most `subscriptions/listen` streams of one client at once
  /// ([McpHttpProtocol.modern]).
  final int maxListenStreamsPerClient;

  /// The most `subscriptions/listen` streams of all clients at once
  /// ([McpHttpProtocol.modern]).
  final int maxListenStreams;

  /// How long an unused session lives ([McpHttpProtocol.streamable]).
  final Duration sessionIdleTimeout;

  /// How often an open stream gets a comment, so proxies keep it open, or
  /// `null` (or zero) for never.
  final Duration? keepAliveInterval;

  /// Whether a client may not end its session with `DELETE`.
  final bool disallowDelete;

  /// Whether `subscriptions/listen` is served ([McpHttpProtocol.modern]).
  final bool subscriptions;

  final _sessions = <String, _HttpSession>{};
  final _listenStreams = <String, int>{};
  var _listenStreamCount = 0;

  /// The sessions open now.
  int get sessionCount => _sessions.length;

  @override
  String get isolateLocalState => switch (protocol) {
    McpHttpProtocol.streamable => 'MCP sessions',
    McpHttpProtocol.modern when subscriptions =>
      'MCP subscriptions/listen streams',
    _ => '',
  };

  @override
  HttpHandler? getHandler(ServerHttpRequest request) =>
      request.path == endpoint ? FunctionHttpHandler(_handle) : null;

  Future<void> _handle(
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async {
    if (request.headers['origin'] case final origin?
        when allowedOrigins.checkOrigin(origin) == null) {
      return await response.send(403, 'Origin not allowed: $origin');
    }
    _expireSessions();
    switch (request.method) {
      case HttpMethod.post:
        return await _post(request, response);
      case HttpMethod.get when protocol == McpHttpProtocol.streamable:
        return await _listen(request, response);
      case HttpMethod.delete
          when protocol == McpHttpProtocol.streamable && !disallowDelete:
        return await _delete(request, response);
      case _:
        response.headers.set('allow', _allowed);
        return await response.send(405, 'Method not allowed');
    }
  }

  String get _allowed => protocol == McpHttpProtocol.streamable
      ? (disallowDelete ? 'GET, POST' : 'GET, POST, DELETE')
      : 'POST';

  Future<void> _post(
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async {
    final McpJsonRpcMessage message;
    try {
      message = McpJsonRpcMessage.fromJson(
        jsonDecode(await request.readBodyText(maxLength: maxRequestSize)),
      );
    } on PayloadTooLargeException {
      return await response.send(413, 'Request too large');
    } on FormatException {
      return await _error(
        response,
        400,
        const McpError(McpError.parseError, 'Parse error'),
      );
    } on McpError catch (error) {
      return await _error(response, 400, error);
    }
    final transport = {
      'headers': request.headers,
      'principal': request.principal,
      'remoteAddress': request.remoteAddress,
    };
    switch (protocol) {
      case McpHttpProtocol.streamable:
        return await _postInSession(request, response, message, transport);
      case McpHttpProtocol.stateless:
        return await _answer(request, response, message, transport, null);
      case McpHttpProtocol.modern:
        if (_headerMismatch(request, message) case final error?) {
          return await _error(response, 400, error, id: _idOf(message));
        }
        if (message case McpJsonRpcRequest(
          method: 'subscriptions/listen',
          :final id,
        )) {
          if (!subscriptions) {
            return await _json(
              response,
              200,
              McpJsonRpcErrorResponse(
                id,
                const McpError(
                  McpError.methodNotFound,
                  'Method not found: subscriptions/listen',
                ),
              ),
            );
          }
          return await _subscribe(request, response, message);
        }
        return await _answer(request, response, message, transport, null);
    }
  }

  Future<void> _postInSession(
    ServerHttpRequest request,
    ServerHttpResponse response,
    McpJsonRpcMessage message,
    Map<String, Object?> transport,
  ) async {
    if (message case McpJsonRpcRequest(method: 'initialize')) {
      if (_sessions.length >= maxSessions) {
        return await response.send(503, 'Too many sessions');
      }
      final client = _clientOf(request);
      if (_sessions.values.where((s) => s.client == client).length >=
          maxSessionsPerClient) {
        return await response.send(429, 'Too many sessions of this client');
      }
      final session = _HttpSession(
        McpServerSession(randomUuid()),
        client,
        request.principal?.name,
      );
      final answer = await server.handle(
        message,
        session: session.session,
        transport: transport,
      );
      if (answer is McpJsonRpcResponse) {
        _sessions[session.session.id] = session;
        response.headers.set(sessionIdHeader, session.session.id);
      }
      return await _json(response, 200, answer!);
    }
    final id = request.headers[sessionIdHeader];
    if (id == null) {
      return await _error(
        response,
        400,
        const McpError(McpError.invalidRequest, 'Missing Mcp-Session-Id'),
        id: _idOf(message),
      );
    }
    final session = _sessionOf(request, id);
    if (session == null) {
      return await _error(
        response,
        404,
        const McpError(McpError.invalidRequest, 'Session not found'),
        id: _idOf(message),
      );
    }
    if (request.headers[protocolVersionHeader] case final version?
        when !McpProtocolVersions.initialized.contains(version)) {
      return await _error(
        response,
        400,
        McpError(
          McpError.invalidRequest,
          'Unsupported protocol version: $version',
        ),
        id: _idOf(message),
      );
    }
    session.touch();
    return await _answer(
      request,
      response,
      message,
      transport,
      session.session,
      push: session.push,
    );
  }

  Future<void> _answer(
    ServerHttpRequest request,
    ServerHttpResponse response,
    McpJsonRpcMessage message,
    Map<String, Object?> transport,
    McpServerSession? session, {
    void Function(McpJsonRpcMessage message)? push,
  }) async {
    if (message is! McpJsonRpcRequest) {
      await server.handle(
        message,
        session: session,
        transport: transport,
        notify: push,
      );
      response.statusCode = 202;
      return await response.close();
    }
    if (!_acceptsEvents(request)) {
      final answer = await server.handle(
        message,
        session: session,
        transport: transport,
      );
      return await _json(response, 200, answer!);
    }
    _openEvents(response);
    final answer = await server.handle(
      message,
      session: session,
      transport: transport,
      notify: (notification) => _event(response, notification),
    );
    _event(response, answer!);
    return await response.close();
  }

  Future<void> _listen(
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async {
    final id = request.headers[sessionIdHeader];
    final session = id == null ? null : _sessionOf(request, id);
    if (session == null) {
      return await response.send(
        id == null ? 400 : 404,
        id == null ? 'Missing Mcp-Session-Id' : 'Session not found',
      );
    }
    if (!_acceptsEvents(request)) {
      return await response.send(406, 'Accept text/event-stream');
    }
    if (session.streams.length >= maxStreamsPerSession) {
      return await response.send(409, 'Too many streams of this session');
    }
    session.touch();
    _openEvents(response);
    final changes = server.changes
        .where(session.session.wants)
        .listen((notification) => _event(response, notification));
    session.streams.add(response);
    await _keepOpen(response);
    await changes.cancel();
    session.streams.remove(response);
  }

  Future<void> _subscribe(
    ServerHttpRequest request,
    ServerHttpResponse response,
    McpJsonRpcRequest message,
  ) async {
    final version = message.meta[McpServer.protocolVersionKey];
    if (version is! String || !server.supportedVersions.contains(version)) {
      return await _json(
        response,
        200,
        McpJsonRpcErrorResponse(
          message.id,
          McpError(
            McpError.unsupportedProtocolVersion,
            'Unsupported protocol version: $version',
            {'supported': server.supportedVersions, 'requested': version},
          ),
        ),
      );
    }
    final filter = switch (message.params?['notifications']) {
      final Map<String, Object?> filter => filter,
      _ => const <String, Object?>{},
    };
    final resources = {
      if (filter['resourceSubscriptions'] case final List<Object?> uris)
        ...uris.whereType<String>(),
    };
    if (resources.length > server.maxResourceSubscriptions) {
      return await _json(
        response,
        200,
        McpJsonRpcErrorResponse(
          message.id,
          McpError(
            McpError.invalidParams,
            'At most ${server.maxResourceSubscriptions} resource '
            'subscriptions a stream',
          ),
        ),
      );
    }
    if (_listenStreamCount >= maxListenStreams) {
      return await _error(
        response,
        503,
        const McpError(
          McpError.invalidRequest,
          'Too many subscriptions/listen streams',
        ),
        id: message.id,
      );
    }
    final client = _clientOf(request);
    final listening = _listenStreams[client] ?? 0;
    if (listening >= maxListenStreamsPerClient) {
      return await _error(
        response,
        429,
        const McpError(
          McpError.invalidRequest,
          'Too many subscriptions/listen streams of this client',
        ),
        id: message.id,
      );
    }
    _listenStreams[client] = listening + 1;
    _listenStreamCount++;
    try {
      await _listenTo(response, message, filter, resources);
    } finally {
      _listenStreamCount--;
      final left = (_listenStreams[client] ?? 1) - 1;
      if (left > 0) {
        _listenStreams[client] = left;
      } else {
        _listenStreams.remove(client);
      }
    }
  }

  Future<void> _listenTo(
    ServerHttpResponse response,
    McpJsonRpcRequest message,
    Map<String, Object?> filter,
    Set<String> resources,
  ) async {
    bool wanted(McpJsonRpcNotification notification) =>
        switch (notification.method) {
          McpServer.toolsListChanged => filter['toolsListChanged'] == true,
          McpServer.promptsListChanged => filter['promptsListChanged'] == true,
          McpServer.resourcesListChanged =>
            filter['resourcesListChanged'] == true,
          McpServer.resourceUpdated => resources.contains(
            notification.params?['uri'],
          ),
          _ => false,
        };
    final subscriptionId = '${message.id}';
    _openEvents(response);
    _event(
      response,
      McpJsonRpcNotification('notifications/subscriptions/acknowledged', {
        '_meta': {_subscriptionIdKey: subscriptionId},
      }),
    );
    final changes = server.changes
        .where(wanted)
        .listen(
          (notification) => _event(
            response,
            McpJsonRpcNotification(notification.method, {
              ...?notification.params,
              '_meta': {_subscriptionIdKey: subscriptionId},
            }),
          ),
        );
    await _keepOpen(response);
    await changes.cancel();
  }

  static const _subscriptionIdKey = 'io.modelcontextprotocol/subscriptionId';

  Future<void> _delete(
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async {
    final id = request.headers[sessionIdHeader];
    if (id == null) {
      return await response.send(400, 'Missing Mcp-Session-Id');
    }
    final session = _sessionOf(request, id);
    if (session == null) {
      return await response.send(404, 'Session not found');
    }
    _sessions.remove(id);
    await session.close();
    response.statusCode = 200;
    return await response.close();
  }

  // The session of [id] when it is the user's of [request]: one opened by
  // another user, or with none, is not found (the MCP specification,
  // "Security Best Practices": session ids bound to the user).
  _HttpSession? _sessionOf(ServerHttpRequest request, String id) =>
      switch (_sessions[id]) {
        final session? when session.user == request.principal?.name => session,
        _ => null,
      };

  // Keeps a stream open until the client goes away, with a comment every
  // keepAliveInterval.
  Future<void> _keepOpen(ServerHttpResponse response) async {
    final interval = keepAliveInterval;
    final timer = interval == null || interval <= Duration.zero
        ? null
        : Timer.periodic(interval, (_) => _write(response, ': keep-alive\n\n'));
    await response.done;
    timer?.cancel();
    await response.close();
  }

  // The key of a client's limits: its address; an IPv6 one its /64, which
  // a host may rotate its addresses through, an IPv4-mapped one its IPv4
  // address.
  static String _clientOf(ServerHttpRequest request) {
    final remote = request.remoteAddress ?? '';
    final address = IpAddress.tryParse(remote);
    if (address == null) {
      return remote;
    }
    final bytes = address.bytes;
    if (address.isV4) {
      return '$address';
    }
    if (bytes.take(10).every((byte) => byte == 0) &&
        bytes[10] == 0xff &&
        bytes[11] == 0xff) {
      return '${IpAddress.fromBytes(bytes.sublist(12))}';
    }
    return '${IpAddress.fromBytes([...bytes.take(8), ...List.filled(8, 0)])}'
        '/64';
  }

  void _expireSessions() {
    final now = DateTime.now();
    final expired = [
      for (final MapEntry(:key, :value) in _sessions.entries)
        if (now.difference(value.lastUsed) > sessionIdleTimeout) key,
    ];
    for (final id in expired) {
      unawaited(_sessions.remove(id)!.close());
    }
  }

  // The 2026-07-28 headers: Mcp-Method is the body's method, Mcp-Name the
  // tool's, prompt's or resource's it names, each Mcp-Param-<name> the
  // argument the tool's schema mirrors into it.
  McpError? _headerMismatch(
    ServerHttpRequest request,
    McpJsonRpcMessage message,
  ) {
    final (method, params) = switch (message) {
      McpJsonRpcRequest(:final method, :final params) => (method, params),
      McpJsonRpcNotification(:final method, :final params) => (method, params),
      _ => (null, null),
    };
    if (method == null) {
      return null;
    }
    final header = request.headers[methodHeader];
    if (header != method) {
      return McpError(
        McpError.headerMismatch,
        'The Mcp-Method header ($header) is not the method ($method)',
      );
    }
    final name = switch (method) {
      'tools/call' || 'prompts/get' => params?['name'],
      'resources/read' => params?['uri'],
      _ => null,
    };
    final nameValue = request.headers[nameHeader];
    if (name != null &&
        (nameValue == null || McpHeaderValues.decode(nameValue) != name)) {
      return McpError(
        McpError.headerMismatch,
        'The Mcp-Name header ($nameValue) is not $name',
      );
    }
    if ((method, name) case ('tools/call', final String tool)) {
      return _paramMismatch(request, tool, params?['arguments']);
    }
    return null;
  }

  McpError? _paramMismatch(
    ServerHttpRequest request,
    String tool,
    Object? arguments,
  ) {
    final properties = switch (server.toolDefinition(tool)?.inputSchema) {
      {'properties': final Map<String, Object?> properties} => properties,
      _ => const <String, Object?>{},
    };
    for (final MapEntry(key: argument, value: schema) in properties.entries) {
      if (schema case {'x-mcp-header': final String header}) {
        final Object? value = arguments is Map ? arguments[argument] : null;
        final sent = request.headers['$paramHeaderPrefix$header'];
        final decoded = sent == null ? null : McpHeaderValues.decode(sent);
        if (value == null && sent == null) {
          continue;
        }
        if (value == null ||
            decoded == null ||
            decoded != McpHeaderValues.text(value)) {
          return McpError(
            McpError.headerMismatch,
            'The Mcp-Param-$header header (${sent ?? 'missing'}) is not the '
            'argument $argument',
          );
        }
      }
    }
    return null;
  }

  static Object? _idOf(McpJsonRpcMessage message) => switch (message) {
    McpJsonRpcRequest(:final id) => id,
    _ => null,
  };

  static bool _acceptsEvents(ServerHttpRequest request) =>
      (request.headers['accept'] ?? '').contains(
        MediaType.textEventStream,
      );

  // Opens a stream of events, its headers sent at once.
  static void _openEvents(ServerHttpResponse response) {
    response
      ..statusCode = 200
      ..headers.contentType = MediaType.textEventStream
      ..headers.set('cache-control', 'no-cache');
    unawaited(response.flush());
  }

  static void _event(ServerHttpResponse response, McpJsonRpcMessage message) =>
      _write(
        response,
        'event: message\ndata: ${jsonEncode(message.toJson())}\n\n',
      );

  static void _write(ServerHttpResponse response, String text) {
    response.write(text);
    unawaited(response.flush());
  }

  static Future<void> _json(
    ServerHttpResponse response,
    int status,
    McpJsonRpcMessage message,
  ) => response.send(
    status,
    jsonEncode(message.toJson()),
    contentType: MediaType.applicationJson,
  );

  static Future<void> _error(
    ServerHttpResponse response,
    int status,
    McpError error, {
    Object? id,
  }) => _json(response, status, McpJsonRpcErrorResponse(id, error));
}

final class _HttpSession {
  _HttpSession(this.session, this.client, this.user);

  final McpServerSession session;
  final String client;

  // The name of the user who opened it, null for none.
  final String? user;
  final streams = <ServerHttpResponse>{};
  DateTime lastUsed = DateTime.now();

  void touch() => lastUsed = DateTime.now();

  // Sends [message] on the session's GET streams.
  void push(McpJsonRpcMessage message) {
    for (final stream in streams) {
      McpHttpServerTransport._event(stream, message);
    }
  }

  Future<void> close() async {
    session.close();
    for (final stream in [...streams]) {
      await stream.close();
    }
  }
}
