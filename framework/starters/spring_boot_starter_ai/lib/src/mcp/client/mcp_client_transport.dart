import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/src/mcp/client/mcp_message_limits.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_header_values.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// How an MCP client reaches its server: it sends requests, answered one
/// by one, and notifications or responses, and hands the messages the
/// server sends by itself (notifications, its requests) to the handler
/// given to [start].
///
/// Spring AI (Java): the MCP Java SDK's `McpClientTransport`.
abstract interface class McpClientTransport {
  /// Connects; [onMessage] gets every message that answers no request of
  /// the client.
  Future<void> start(void Function(McpJsonRpcMessage message) onMessage);

  /// The server's answer to [request] (a result or an error); the
  /// messages the server sends on the way reach the handler of [start].
  /// After [timeout] (when given) it fails with a [TimeoutException] that
  /// names the server and the method, and the request is forgotten: its
  /// answer is no longer read, a later one is dropped.
  Future<McpJsonRpcMessage> request(
    McpJsonRpcRequest request, {
    Duration? timeout,
  });

  /// Sends [message], a notification or a response to the server's
  /// request; what the server answers it with is read and dropped. After
  /// [timeout] (when given) it fails with a [TimeoutException] and that
  /// answer is no longer read.
  Future<void> send(McpJsonRpcMessage message, {Duration? timeout});

  /// Disconnects, ending the session, and waits at most [timeout] (when
  /// given) for the server to take its end. The requests on their way
  /// fail, and so does every later one.
  Future<void> close({Duration? timeout});
}

/// The arguments of each tool a 2026-07-28 server mirrors into
/// `Mcp-Param-<name>` headers (those its listed schema marks with
/// `x-mcp-header`), learned from its `tools/list` answers. The transports
/// of the clients of one connection share one, so a client that did not
/// list the tools itself (a listing kept for every request) still sends
/// the headers.
///
/// Spring AI (Java): the MCP Java SDK's `ToolParamHeaders`.
final class McpToolParamHeaders {
  // By tool, the arguments its schema mirrors into headers, and their
  // headers' names.
  final _byTool = <String, Map<String, String>>{};

  /// Learns the headers of the tools of [listResult], a `tools/list`
  /// answer.
  void learn(Map<String, Object?> listResult) {
    final tools = switch (listResult['tools']) {
      final List<Object?> tools => tools,
      _ => const <Object?>[],
    };
    for (final tool in tools) {
      if (tool case {
        'name': final String name,
        'inputSchema': {'properties': final Map<String, Object?> properties},
      }) {
        _byTool[name] = {
          for (final MapEntry(:key, :value) in properties.entries)
            if (value case {'x-mcp-header': final String header}) key: header,
        };
      }
    }
  }

  /// The arguments of [tool] mirrored, by their headers' names.
  Map<String, String> of(String tool) => _byTool[tool] ?? const {};
}

/// The server forgot the session (an HTTP 404 for its `Mcp-Session-Id`):
/// the client initializes again.
final class McpSessionExpiredException implements Exception {
  /// The failure.
  const McpSessionExpiredException();

  @override
  String toString() => 'McpSessionExpiredException: the session ended';
}

/// The Streamable HTTP transport of an MCP client: each message a `POST`
/// to [url], answered with JSON or with a stream of events (the request's
/// notifications, then its answer), on the application's [HttpTransport]
/// (its allowed addresses, timeouts and TLS apply).
///
/// With [modern] (the 2026-07-28 revision) every request names its method
/// and tool, prompt or resource in `Mcp-Method` and `Mcp-Name`, a tool
/// call repeats the arguments its listed schema marks with `x-mcp-header`
/// in `Mcp-Param-<name>` headers (the values encoded as
/// [McpHeaderValues] says), and there is no session; otherwise the
/// `Mcp-Session-Id` of `initialize` goes with every message and `DELETE`
/// ends it. With [listen], the server's
/// own notifications come on a `GET` stream (or, with [modern], a
/// `subscriptions/listen` stream of [listenFilter]).
///
/// A body, or one event of a stream, larger than [maxMessageSize] bytes
/// fails its request (it is not read further): the answer of a request,
/// the body of a notification or of the client's answer to the server
/// (read and dropped), of a `404` or of a refused listen stream; the
/// body of the `DELETE` that ends the session is read up to it and left.
/// A message of the server that the client cannot read is dropped.
///
/// A listen request answered `200` with no event stream is not read as
/// one: with [modern] a JSON answer is the JSON-RPC answer that ends it
/// (an error, which refused it, logged as a warning), and any other
/// answer, as without [modern], is logged as a warning naming the status
/// and the content type (never the body) and left.
///
/// A request, a notification, an answer to the server or the `DELETE`
/// whose timeout runs out is given up: aborted while the headers of its
/// answer have not arrived, its body cancelled (which closes the
/// connection) after them, so a body that trickles or an event stream
/// without end holds neither the connection nor the client. [close] does
/// the same to every exchange on its way and to the listen stream, and
/// fails every later request.
///
/// Spring AI (Java): the MCP Java SDK's
/// `HttpClientStreamableHttpTransport` and its modern transport.
final class McpStreamableHttpClientTransport implements McpClientTransport {
  /// The transport to [url] on [http].
  McpStreamableHttpClientTransport(
    this.url,
    this.http, {
    this.modern = false,
    this.listen = false,
    this.listenFilter = const {
      'toolsListChanged': true,
      'promptsListChanged': true,
      'resourcesListChanged': true,
    },
    this.headers = const {},
    this.maxMessageSize = defaultMcpMaxMessageSize,
    McpToolParamHeaders? toolParamHeaders,
  }) : toolParamHeaders = toolParamHeaders ?? McpToolParamHeaders();

  static const _log = SpringLog('spring.ai.mcp.client');

  /// The arguments each tool mirrors into headers (2026-07-28), learned
  /// from the `tools/list` answers; the transports of the clients of one
  /// connection share one.
  final McpToolParamHeaders toolParamHeaders;

  /// The server's endpoint, such as `http://localhost:8080/mcp`.
  final Uri url;

  /// What sends the requests.
  final HttpTransport http;

  /// Whether the server speaks the 2026-07-28 revision.
  final bool modern;

  /// Whether the server's own notifications are listened to.
  final bool listen;

  /// The notifications a 2026-07-28 listen stream asks for.
  final Map<String, Object?> listenFilter;

  /// Headers sent with every request, such as an `authorization`.
  final Map<String, String> headers;

  /// The largest body or event read from the server, in bytes.
  final int maxMessageSize;

  /// The session's id, or `null` before `initialize` (or with [modern]).
  String? sessionId;

  /// The revision negotiated, sent as `MCP-Protocol-Version`, or `null`.
  String? protocolVersion;

  void Function(McpJsonRpcMessage message)? _onMessage;
  var _closed = false;

  // The exchanges on their way, the listen stream's included: close stops
  // them.
  final _exchanges = <_Exchange>{};

  // The server as a failure names it: its URL without the query, which
  // may hold a key.
  String get _server {
    final address = Uri(
      scheme: url.scheme,
      host: url.host,
      port: url.hasPort ? url.port : null,
      path: url.path,
    );
    return 'at $address';
  }

  @override
  Future<void> start(void Function(McpJsonRpcMessage message) onMessage) async {
    _onMessage = onMessage;
    _closed = false;
  }

  /// Starts listening to the server's own notifications; nothing when
  /// [listen] is off, the transport is closed or the server streams none
  /// (any status but `200`, or a `200` with no event stream, which is
  /// logged).
  Future<void> startListening(Map<String, Object?> meta) async {
    if (!listen || _closed) {
      return;
    }
    final exchange = _open();
    final StreamedHttpResponse response;
    final Stream<List<int>> body;
    try {
      response = await http.stream(
        modern
            ? _post(
                McpJsonRpcRequest('listen-1', 'subscriptions/listen', {
                  '_meta': meta,
                  'notifications': listenFilter,
                }),
                abort: exchange.abort,
              )
            : HttpRequest(
                method: HttpMethod.get,
                url: url,
                headers: _headers(accept: MediaType.textEventStream),
                abort: exchange.abort,
              ),
      );
      body = exchange.body(response);
    } on Object {
      _finish(exchange);
      return;
    }
    if (response.statusCode.value != 200) {
      try {
        await drainMcpBody(body, maxMessageSize);
      } on Object {
        // Nothing listens: the server streams no notifications.
      } finally {
        _finish(exchange);
      }
      return;
    }
    final type = response.headers.contentType ?? '';
    if (!_isMediaType(type, MediaType.textEventStream)) {
      try {
        await _notListened(body, type);
      } on Object {
        // Over max-message-size, or stopped: nothing listens anyway.
      } finally {
        _finish(exchange);
      }
      return;
    }
    unawaited(
      body
          .transform(McpEventSizeLimit(maxMessageSize))
          .transform(const SseDecoder())
          .forEach((event) {
            if (_message(event.data) case final message?
                when !exchange.isStopped) {
              _deliver(message);
            }
          })
          .catchError((Object _) {})
          .whenComplete(() => _finish(exchange)),
    );
  }

  // A listen request answered 200 with no event stream, of the content
  // [type]. Revision 2026-07-28 (Streamable HTTP, Sending Messages, 6)
  // answers every request, subscriptions/listen among them, with
  // application/json or text/event-stream, and the client must read both:
  // a JSON answer is the JSON-RPC answer that ends the listen request at
  // once (an error refused it). Revisions 2025-03-26 to 2025-11-25
  // (Streamable HTTP, Listening for Messages from the Server, 3) answer the
  // GET with text/event-stream or 405 only. Any other answer (a page that
  // answered in the server's place, say) is no stream: it is logged with
  // its status and content type, never its body, and left.
  Future<void> _notListened(Stream<List<int>> body, String type) async {
    if (modern && _isMediaType(type, MediaType.applicationJson)) {
      final bytes = await readMcpBody(body, maxMessageSize);
      switch (_message(_strictText(bytes))) {
        case McpJsonRpcErrorResponse(:final error):
          _log.warning(
            'The MCP server $_server refused subscriptions/listen '
            '(${error.code}: ${error.message}): its notifications are not '
            'listened to',
          );
        case McpJsonRpcResponse():
          _log.info(
            'The MCP server $_server ended subscriptions/listen at once: its '
            'notifications are not listened to',
          );
        default:
          _log.warning(
            'The MCP server $_server answered subscriptions/listen with '
            'HTTP 200 and ${bytes.length} bytes of [$type] that are no '
            'JSON-RPC answer: its notifications are not listened to',
          );
      }
      return;
    }
    _log.warning(
      'The MCP server $_server answered '
      "${modern ? 'subscriptions/listen' : 'the request of its listen stream'} "
      'with HTTP 200 and the content type [${type.isEmpty ? 'none' : type}], '
      'not [${MediaType.textEventStream}]: its notifications are not '
      'listened to',
    );
    await drainMcpBody(body, maxMessageSize);
  }

  // Whether the content [type] is [mediaType], its parameters aside.
  static bool _isMediaType(String type, String mediaType) =>
      type.split(';').first.trim().toLowerCase() == mediaType;

  // The text of [bytes], or null when they are not valid UTF-8.
  static String? _strictText(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<McpJsonRpcMessage> request(
    McpJsonRpcRequest request, {
    Duration? timeout,
  }) async {
    final exchange = _open();
    try {
      final answer = await _within(
        timeout,
        exchange,
        _exchange(request, exchange),
        () => 'did not answer ${request.method}',
      );
      if (modern &&
          request.method == 'tools/list' &&
          answer is McpJsonRpcResponse) {
        toolParamHeaders.learn(answer.result);
      }
      return answer;
    } on Object catch (error, stackTrace) {
      // Stopped: by its timeout, or by close (its abort, or the end of its
      // body, is what stopping it caused).
      Error.throwWithStackTrace(exchange.reason ?? error, stackTrace);
    } finally {
      _finish(exchange);
    }
  }

  // An exchange of its own, refused once the transport is closed.
  _Exchange _open() {
    if (_closed) {
      throw _closedError();
    }
    final exchange = _Exchange();
    _exchanges.add(exchange);
    return exchange;
  }

  void _finish(_Exchange exchange) {
    _exchanges.remove(exchange);
    exchange.stop(_Exchange.finished);
  }

  // [work] of [exchange], given up after [timeout]: the exchange is
  // stopped and it fails with a TimeoutException naming the server and
  // what it did not do.
  Future<T> _within<T>(
    Duration? timeout,
    _Exchange exchange,
    Future<T> work,
    String Function() what,
  ) => timeout == null
      ? work
      : work.timeout(
          timeout,
          onTimeout: () {
            final failure = TimeoutException(
              'The MCP server $_server ${what()}',
              timeout,
            );
            exchange.stop(failure);
            throw failure;
          },
        );

  McpError _closedError() => McpError(
    McpError.internalError,
    'The Streamable HTTP transport to the MCP server $_server is closed',
  );

  Future<McpJsonRpcMessage> _exchange(
    McpJsonRpcRequest request,
    _Exchange exchange,
  ) async {
    final response = await http.stream(
      _post(request, abort: exchange.abort),
    );
    final body = exchange.body(response);
    final status = response.statusCode.value;
    if (status == 404 && sessionId != null) {
      await _expired(body);
    }
    if (request.method == 'initialize') {
      sessionId = response.headers['mcp-session-id'] ?? sessionId;
    }
    final type = response.headers.contentType ?? '';
    if (type.startsWith(MediaType.textEventStream)) {
      McpJsonRpcMessage? answer;
      await for (final event
          in body
              .transform(McpEventSizeLimit(maxMessageSize))
              .transform(const SseDecoder())) {
        final message = _message(event.data);
        if (message
            case McpJsonRpcResponse(:final id) ||
                McpJsonRpcErrorResponse(:final Object id)
            when id == request.id) {
          answer = message;
          break;
        }
        if (message != null && !exchange.isStopped) {
          _deliver(message);
        }
      }
      return answer ??
          (throw McpError(
            McpError.internalError,
            'The stream of ${request.method} ended without its answer',
          ));
    }
    final bytes = await readMcpBody(body, maxMessageSize);
    final message = _message(_answerText(bytes, status, type, request.method));
    if (message is McpJsonRpcResponse || message is McpJsonRpcErrorResponse) {
      return message!;
    }
    // Its status, content type and size, never its body: a page that
    // answered in the server's place, or one that repeats the request.
    throw McpError(
      McpError.internalError,
      'HTTP $status from the MCP server $_server: its answer to '
      '${request.method} is no JSON-RPC answer (${bytes.length} bytes, '
      '${type.isEmpty ? 'no Content-Type' : type})',
    );
  }

  // The text of an answer that is no stream: a success's strictly, as the
  // JSON-RPC message it must be, where bytes replaced would hand on a
  // result that is not the server's; an error's with replacement
  // characters, for its message.
  static String _answerText(
    List<int> bytes,
    int status,
    String type,
    String method,
  ) {
    try {
      return utf8.decode(bytes);
    } on FormatException catch (error) {
      if (status < 200 || status > 299) {
        return utf8.decode(bytes, allowMalformed: true);
      }
      throw McpError(
        McpError.parseError,
        'HTTP $status from the MCP server: its answer to $method is not '
        'valid UTF-8 (${bytes.length} bytes, '
        '${type.isEmpty ? 'no Content-Type' : type}): ${error.message}',
      );
    }
  }

  @override
  Future<void> send(McpJsonRpcMessage message, {Duration? timeout}) async {
    final exchange = _open();
    try {
      await _within(
        timeout,
        exchange,
        _send(message, exchange),
        () => switch (message) {
          McpJsonRpcNotification(:final method) ||
          McpJsonRpcRequest(:final method) => 'did not take $method',
          McpJsonRpcResponse(:final Object? id) ||
          McpJsonRpcErrorResponse(
            :final Object? id,
          ) => 'did not take the answer to its request $id',
        },
      );
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(exchange.reason ?? error, stackTrace);
    } finally {
      _finish(exchange);
    }
  }

  Future<void> _send(McpJsonRpcMessage message, _Exchange exchange) async {
    final response = await http.stream(
      _post(message, abort: exchange.abort),
    );
    final body = exchange.body(response);
    if (response.statusCode.value == 404 && sessionId != null) {
      await _expired(body);
    }
    await drainMcpBody(body, maxMessageSize);
  }

  // The server forgot the session: its answer is read and dropped (up to
  // maxMessageSize, the rest left), and the client initializes again.
  Future<Never> _expired(Stream<List<int>> body) async {
    sessionId = null;
    try {
      await drainMcpBody(body, maxMessageSize);
    } on McpError {
      // Over the limit: the rest is left, the session ended anyway.
    }
    throw const McpSessionExpiredException();
  }

  @override
  Future<void> close({Duration? timeout}) async {
    _closed = true;
    final closed = _closedError();
    for (final exchange in [..._exchanges]) {
      exchange.stop(closed);
    }
    _exchanges.clear();
    if (sessionId case final id? when !modern) {
      sessionId = null;
      final exchange = _Exchange();
      try {
        await _within(
          timeout,
          exchange,
          _endSession(id, exchange),
          () => 'did not take the end of its session',
        );
      } on Object {
        // The server may be gone already, answer more than it should, or
        // not in time.
      } finally {
        exchange.stop(closed);
      }
    }
  }

  Future<void> _endSession(String id, _Exchange exchange) async {
    final response = await http.stream(
      HttpRequest(
        method: HttpMethod.delete,
        url: url,
        headers: _headers()..set('mcp-session-id', id),
        abort: exchange.abort,
      ),
    );
    await drainMcpBody(exchange.body(response), maxMessageSize);
  }

  HttpRequest _post(McpJsonRpcMessage message, {Future<void>? abort}) {
    final requestHeaders = _headers(
      accept: '${MediaType.applicationJson}, ${MediaType.textEventStream}',
    )..contentType = MediaType.applicationJson;
    if (modern) {
      final (method, params) = switch (message) {
        McpJsonRpcRequest(:final method, :final params) => (method, params),
        McpJsonRpcNotification(:final method, :final params) => (
          method,
          params,
        ),
        _ => (null, null),
      };
      if (method != null) {
        requestHeaders.set('mcp-method', method);
        final name = switch (method) {
          'tools/call' || 'prompts/get' => params?['name'],
          'resources/read' => params?['uri'],
          _ => null,
        };
        if (name is String) {
          requestHeaders.set('mcp-name', McpHeaderValues.encode(name));
        }
        if ((method, params?['arguments']) case (
          'tools/call',
          final Map<String, Object?> arguments,
        )) {
          for (final MapEntry(key: argument, value: header)
              in toolParamHeaders.of('$name').entries) {
            if (arguments[argument] case final Object value) {
              requestHeaders.set(
                'mcp-param-$header',
                McpHeaderValues.encode(value),
              );
            }
          }
        }
      }
    }
    return HttpRequest(
      method: HttpMethod.post,
      url: url,
      headers: requestHeaders,
      body: utf8.encode(jsonEncode(message.toJson())),
      abort: abort,
    );
  }

  HttpHeaders _headers({String? accept}) {
    final result = HttpHeaders(headers);
    if (accept != null) {
      result.set('accept', accept);
    }
    if (sessionId case final id? when !modern) {
      result.set('mcp-session-id', id);
    }
    if (protocolVersion case final version? when !modern) {
      result.set('mcp-protocol-version', version);
    }
    return result;
  }

  // Hands [message] to the client; one it fails to read is dropped, not
  // the request it came with.
  void _deliver(McpJsonRpcMessage message) {
    try {
      _onMessage?.call(message);
    } on Object {
      // The client logs what it cannot read.
    }
  }

  static McpJsonRpcMessage? _message(String? text) {
    if (text == null || text.trim().isEmpty) {
      return null;
    }
    try {
      return McpJsonRpcMessage.fromJson(jsonDecode(text));
    } on FormatException {
      return null;
    } on McpError {
      return null;
    }
  }
}

/// One exchange of the transport with its server: its request, given up
/// ([abort]) while the headers of the answer have not arrived, then the
/// answer's [body], cancelled when the exchange is [stop]ped (an
/// `HttpTransport` closes the connection of a body cancelled).
final class _Exchange {
  /// What an exchange that ended by itself is stopped with: nothing reads
  /// it any longer.
  static final finished = StateError('The exchange with the MCP server ended');

  final _stopped = Completer<void>();
  Object? _reason;
  Stream<List<int>>? _unread;
  StreamSubscription<List<int>>? _reading;
  StreamController<List<int>>? _relay;

  /// Completes when the exchange is stopped: the request's `abort`.
  Future<void> get abort => _stopped.future;

  /// Whether the exchange is stopped.
  bool get isStopped => _stopped.isCompleted;

  /// Why the exchange was stopped, or `null` while it is not.
  Object? get reason => _reason;

  /// The body of [response], which ends with the reason of [stop] once the
  /// exchange is stopped; when it is already, the body is cancelled and
  /// that reason thrown.
  Stream<List<int>> body(StreamedHttpResponse response) {
    final source = response.body;
    if (isStopped) {
      source.listen(null).cancel().ignore();
      Error.throwWithStackTrace(_reason!, StackTrace.current);
    }
    _unread = source;
    late final StreamController<List<int>> relay;
    relay = _relay = StreamController<List<int>>(
      sync: true,
      onListen: () {
        if (isStopped) {
          return;
        }
        _unread = null;
        _reading = source.listen(
          relay.add,
          onError: relay.addError,
          onDone: relay.close,
        );
      },
      onPause: () => _reading?.pause(),
      onResume: () => _reading?.resume(),
      onCancel: () {
        final reading = _reading;
        _reading = null;
        return reading?.cancel();
      },
    );
    return relay.stream;
  }

  /// Stops the exchange, for [reason]: its request is aborted, or the body
  /// of its answer cancelled, its reader getting [reason].
  void stop(Object reason) {
    if (isStopped) {
      return;
    }
    _reason = reason;
    _stopped.complete();
    if (_unread case final unread?) {
      _unread = null;
      unread.listen(null).cancel().ignore();
    }
    final reading = _reading;
    _reading = null;
    reading?.cancel().ignore();
    if (_relay case final relay? when !relay.isClosed) {
      relay.addError(reason);
      unawaited(relay.close());
    }
  }
}
