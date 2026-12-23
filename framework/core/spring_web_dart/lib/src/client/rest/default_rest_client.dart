import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_web_dart/src/client/http_request.dart';
import 'package:spring_web_dart/src/client/http_response.dart';
import 'package:spring_web_dart/src/client/http_transport.dart';
import 'package:spring_web_dart/src/client/rest/api_version_inserter.dart';
import 'package:spring_web_dart/src/client/rest/client_http_request_interceptor.dart';
import 'package:spring_web_dart/src/client/rest/http_message_converter.dart';
import 'package:spring_web_dart/src/client/rest/request_values.dart';
import 'package:spring_web_dart/src/client/rest/rest_client.dart';
import 'package:spring_web_dart/src/client/rest/rest_client_exception.dart';
import 'package:spring_web_dart/src/client/rest/uri_builder.dart';
import 'package:spring_web_dart/src/client/rest/uri_template.dart';
import 'package:spring_web_dart/src/client/streamed_http_response.dart';
import 'package:spring_web_dart/src/client/streaming_body.dart';
import 'package:spring_web_dart/src/http_headers.dart';
import 'package:spring_web_dart/src/http_method.dart';
import 'package:spring_web_dart/src/http_secrets.dart';
import 'package:spring_web_dart/src/http_status.dart';
import 'package:spring_web_dart/src/media_type.dart';
import 'package:spring_web_dart/src/response_entity.dart';
import 'package:spring_web_dart/src/sse/event_stream.dart';
import 'package:spring_web_dart/src/sse/server_sent_event.dart';
import 'package:spring_web_dart/src/sse/sse_connection.dart';

/// The [RestClient] that `RestClientBuilder.build` returns. Not exported:
/// applications see the interface.
final class DefaultRestClient implements RestClient {
  /// A client with the settings of the builder, frozen.
  DefaultRestClient(
    this._builder, {
    required this.baseUrl,
    required this.defaultUriVariables,
    required this.defaultHeaders,
    required this.defaultCookies,
    required this.defaultRequests,
    required this.statusHandlers,
    required this.interceptors,
    required this.converters,
    required this.transport,
    required this.readTimeout,
    required this.connectTimeout,
    required this.followRedirects,
    required this.sensitiveHeaders,
    this.defaultApiVersion,
    this.apiVersionInserter,
  });

  // The builder as it was, for mutate.
  final RestClientBuilder _builder;

  /// The base URL, or `null`.
  final String? baseUrl;

  /// The values of variables the calls do not give.
  final Map<String, Object?> defaultUriVariables;

  /// The headers of every request (read-only).
  final HttpHeaders defaultHeaders;

  /// The cookies of every request.
  final Map<String, List<String>> defaultCookies;

  /// Run on every new request spec.
  final List<void Function(RequestHeadersSpec spec)> defaultRequests;

  /// The builder's status handlers, in order.
  final List<StatusHandler> statusHandlers;

  /// The interceptors, the first outermost.
  final List<ClientHttpRequestInterceptor> interceptors;

  /// The converters, asked in order.
  final List<HttpMessageConverter> converters;

  /// Sends the requests.
  final HttpTransport transport;

  /// The requests' read timeout.
  final Duration? readTimeout;

  /// The requests' connect timeout.
  final Duration? connectTimeout;

  /// Whether the transport follows redirects.
  final bool followRedirects;

  /// More credential headers, in lower case.
  final Set<String> sensitiveHeaders;

  /// The API version of the calls that give none; `null`: none.
  final Object? defaultApiVersion;

  /// Puts a call's API version into its request; `null`: none.
  final ApiVersionInserter? apiVersionInserter;

  /// [url] with the API [version] put in by the [apiVersionInserter], which
  /// may put it into [headers] too. Throws a [StateError] when the
  /// client has no inserter, as Spring's
  /// `Assert.state(apiVersionInserter != null, ...)`.
  Uri insertApiVersion(Object version, Uri url, HttpHeaders headers) {
    final inserter = apiVersionInserter;
    if (inserter == null) {
      throw StateError(
        'No ApiVersionInserter configured: the call asks for the API '
        'version "$version" and the RestClient has no way to send it. Set '
        'RestClientBuilder.apiVersionInserter(ApiVersionInserter.useHeader'
        "('API-Version')), or the group's "
        'spring.http.serviceclient.<group>.apiversion.insert.*',
      );
    }
    inserter.insertVersionIntoHeaders(version, headers);
    return inserter.insertVersionIntoUri(version, url);
  }

  static const _log = SpringLog('web.client.RestClient');

  /// How many templates a client keeps; then it starts again.
  static const templateCacheSize = 256;

  final _templates = <String, UriTemplate>{};

  @override
  RequestHeadersUriSpec get() => _headersSpec(HttpMethod.get);

  @override
  RequestHeadersUriSpec head() => _headersSpec(HttpMethod.head);

  @override
  RequestBodyUriSpec post() => _bodySpec(HttpMethod.post);

  @override
  RequestBodyUriSpec put() => _bodySpec(HttpMethod.put);

  @override
  RequestBodyUriSpec patch() => _bodySpec(HttpMethod.patch);

  @override
  RequestHeadersUriSpec delete() => _headersSpec(HttpMethod.delete);

  @override
  RequestHeadersUriSpec options() => _headersSpec(HttpMethod.options);

  @override
  RequestBodyUriSpec method(HttpMethod method) => _bodySpec(method);

  @override
  RestClientBuilder mutate() => _builder.clone();

  RequestHeadersUriSpec _headersSpec(HttpMethod method) =>
      _initialized<_HeadersSpec>(_HeadersSpec(this, method));

  RequestBodyUriSpec _bodySpec(HttpMethod method) =>
      _initialized<_BodySpec>(_BodySpec(this, method));

  S _initialized<S extends _RequestSpec>(S spec) {
    for (final initializer in defaultRequests) {
      initializer(spec as RequestHeadersSpec);
    }
    return spec;
  }

  /// The URI of [template] with [variables], relative to [baseUrl].
  Uri expand(String template, Object? variables) {
    var compiled = _templates[template];
    if (compiled == null) {
      if (_templates.length >= templateCacheSize) {
        _templates.clear();
      }
      compiled = _templates[template] = UriTemplate(_withBase(template));
    }
    return compiled.expand(variables, defaultUriVariables);
  }

  static final _scheme = RegExp('^[a-zA-Z][a-zA-Z0-9+.-]*:');

  // [template] put after the base URL: one `/` between the paths, the
  // base's query before the template's.
  String _withBase(String template) {
    final base = baseUrl;
    if (base == null || base.isEmpty || _scheme.hasMatch(template)) {
      return template;
    }
    final (basePath, baseQuery) = _splitQuery(base);
    final (path, query) = _splitQuery(template);
    final String joined;
    if (path.isEmpty) {
      joined = basePath;
    } else if (basePath.endsWith('/') && path.startsWith('/')) {
      joined = '$basePath${path.substring(1)}';
    } else if (basePath.endsWith('/') || path.startsWith('/')) {
      joined = '$basePath$path';
    } else {
      joined = '$basePath/$path';
    }
    final queries = [?baseQuery, ?query];
    return queries.isEmpty ? joined : '$joined?${queries.join('&')}';
  }

  static (String, String?) _splitQuery(String text) {
    final question = text.indexOf('?');
    return question < 0
        ? (text, null)
        : (text.substring(0, question), text.substring(question + 1));
  }

  /// The body of [response] read as [type] by the first converter that can;
  /// an empty body is `null` for a nullable [type].
  Object? readBody(TypeInfo<Object?> type, HttpResponse response) {
    final bytes = response.bodyBytes;
    final status = response.statusCode;
    if (bytes.isEmpty ||
        status == HttpStatus.noContent ||
        status == HttpStatus.notModified) {
      if (type.nullable) {
        return null;
      }
      throw RestClientException(
        'The response ${_describe(response)} has no body, expected $type',
      );
    }
    return readBytes(type, bytes, response.headers.contentType, response);
  }

  /// [bytes] of [contentType] read as [type]; [response] names the call in
  /// errors. An invalid [contentType] is an [InvalidMediaTypeException],
  /// before any converter reads, as Spring Framework 7.1's `RestClient`
  /// throws it.
  Object? readBytes(
    TypeInfo<Object?> type,
    Uint8List bytes,
    String? contentType, [
    HttpResponse? response,
  ]) {
    if (contentType != null && contentType.trim().isNotEmpty) {
      MediaType.parse(contentType);
    }
    for (final converter in converters) {
      if (converter.canRead(type, contentType)) {
        try {
          return converter.read(type, bytes, contentType);
        } on Object catch (error) {
          throw RestClientException(
            'Error while extracting the response '
            '${response == null ? '' : '${_describe(response)} '}'
            'for type [$type] and content type [${contentType ?? 'none'}]: '
            '$error',
            cause: error,
          );
        }
      }
    }
    final message =
        'No HttpMessageConverter for type [$type] and content type '
        '[${contentType ?? 'none'}]';
    if (response == null) {
      throw RestClientException(message);
    }
    throw UnknownContentTypeException(
      '$message (${_describe(response)}, ${bytes.length} bytes)',
      statusCode: response.statusCode,
      headers: response.headers,
      targetType: type,
      request: response.request,
      bodyBytes: bytes,
    );
  }

  static String _describe(HttpResponse response) {
    final request = response.request;
    return request == null
        ? '(${response.statusCode})'
        : 'of ${request.method.value} ${_withoutQuery(request.url)} '
              '(${response.statusCode})';
  }

  // [url] as a message shows it: without its user-info, which may hold a
  // password, and without its query, which may hold a token.
  static String _withoutQuery(Uri url) {
    var text = url.toString();
    if (url.userInfo.isNotEmpty) {
      text = text.replaceFirst('//${url.userInfo}@', '//');
    }
    final question = text.indexOf('?');
    return question < 0 ? text : text.substring(0, question);
  }

  /// The body reader that exceptions and exchanges use.
  Object? Function(TypeInfo<Object?> type) readerOf(HttpResponse response) =>
      (type) => readBody(type, response);

  /// Runs [request] through the interceptors to [terminal]. A streamed
  /// body passes them as a stream when all of them are
  /// [StreamingClientHttpRequestInterceptor]s; otherwise it is read whole
  /// first and they get the bytes, as Spring's interceptors do.
  Future<HttpResponse> intercepted(
    HttpRequest request,
    Future<HttpResponse> Function(HttpRequest request, List<int>? body)
    terminal,
  ) {
    if (interceptors.isEmpty) {
      return terminal(request, request.body);
    }
    if (request.streamingBody case final streaming? when !_interceptorsStream) {
      return _buffered(request, streaming, terminal);
    }
    return _Chain(interceptors, 0, terminal).execute(request, request.body);
  }

  // Whether every interceptor lets a streamed body through unread.
  late final bool _interceptorsStream = interceptors.every(
    (interceptor) => interceptor is StreamingClientHttpRequestInterceptor,
  );

  // Spring's InterceptingClientHttpRequest: the interceptors get the body
  // as bytes, read whole from [streaming].
  Future<HttpResponse> _buffered(
    HttpRequest request,
    StreamingBody streaming,
    Future<HttpResponse> Function(HttpRequest request, List<int>? body)
    terminal,
  ) async {
    final Uint8List bytes;
    try {
      bytes = await streaming.toBytes();
    } on NonRepeatableBodyException {
      rethrow;
    } on Exception catch (error) {
      throw ResourceAccessException(
        'I/O error on ${request.method.value} request for '
        '"${_withoutQuery(request.url)}": the request body failed: $error',
        cause: error,
      );
    }
    return await _Chain(
      interceptors,
      0,
      terminal,
    ).execute(request.withBody(body: bytes), bytes);
  }

  /// [request] as it is sent: with [body] (without, its streamed body when
  /// it has one), and its timeouts cut to what is left of the deadline of
  /// the code that sends it (the shorter of the two).
  HttpRequest prepared(HttpRequest request, List<int>? body) {
    final left = RequestDeadline.current?.remaining;
    if (left == null && identical(body, request.body)) {
      return request;
    }
    return HttpRequest(
      method: request.method,
      url: request.url,
      headers: request.headers,
      body: body,
      streamingBody: body == null ? request.streamingBody : null,
      timeout: _shorter(request.timeout, left),
      readTimeout: _shorter(request.readTimeout, left),
      connectTimeout: request.connectTimeout,
      followRedirects: request.followRedirects,
      sensitiveHeaders: request.sensitiveHeaders,
      abort: request.abort,
      attributes: request.attributes,
    );
  }

  static Duration? _shorter(Duration? timeout, Duration? left) =>
      timeout == null || (left != null && left < timeout) ? left : timeout;

  /// Fails when the deadline of the code that sends [request] has passed.
  void checkDeadline(HttpRequest request) {
    final deadline = RequestDeadline.current;
    if (deadline != null && deadline.isExpired) {
      throw ResourceAccessException(
        'I/O error on ${request.method.value} request for '
        '"${_withoutQuery(request.url)}": the deadline of the enclosing '
        'request (${deadline.budget.inMilliseconds} ms) has passed',
        cause: RequestDeadlineExceededException(deadline.budget),
      );
    }
  }

  /// The [ResourceAccessException] of a transport [error] for [request].
  ResourceAccessException accessFailure(
    HttpRequest request,
    HttpTransportException error,
  ) {
    final deadline = RequestDeadline.current;
    final atDeadline =
        deadline != null &&
        error.isTimeout &&
        deadline.remaining <= const Duration(milliseconds: 5);
    final limit = atDeadline
        ? ' (the deadline of the enclosing request, '
              '${deadline.budget.inMilliseconds} ms, has passed)'
        : '';
    return ResourceAccessException(
      'I/O error on ${request.method.value} request for '
      '"${_withoutQuery(request.url)}": ${error.message}$limit',
      cause: error,
    );
  }

  /// Sends [request] whole (the terminal of a normal call).
  Future<HttpResponse> send(HttpRequest request, List<int>? body) async {
    checkDeadline(request);
    final sent = prepared(request, body);
    final watch = _logRequest(sent);
    try {
      final response = await transport.send(sent);
      _logResponse(response.statusCode, watch);
      return response;
    } on HttpTransportException catch (error) {
      _logFailure(error.message, watch);
      throw accessFailure(sent, error);
    } on DataBufferLimitException catch (error) {
      _logFailure(error.message, watch);
      rethrow;
    }
  }

  /// Sends [request] (the terminal of a streamed call): a 2xx answer once
  /// its headers are there, its body still coming; any other one read
  /// whole, as [send] reads it.
  Future<StreamedAnswer> connect(HttpRequest request, List<int>? body) async {
    checkDeadline(request);
    final sent = prepared(request, body);
    final watch = _logRequest(sent);
    try {
      final answer = await transport.stream(sent);
      _logResponse(answer.statusCode, watch);
      if (!answer.isSuccess) {
        final whole = await answer.read();
        return StreamedAnswer(whole);
      }
      final head = HttpResponse(
        answer.statusCode,
        headers: answer.headers,
        request: answer.request ?? sent,
      );
      return StreamedAnswer(head, live: answer);
    } on HttpTransportException catch (error) {
      _logFailure(error.message, watch);
      throw accessFailure(sent, error);
    }
  }

  Stopwatch? _logRequest(HttpRequest request) {
    if (!_log.isEnabled(SpringLogLevel.debug)) {
      return null;
    }
    final shown = HttpSecrets.maskedUrl(request.url, mask: '***');
    _log.debug('---> ${request.method.value} $shown');
    if (_log.isEnabled(SpringLogLevel.trace)) {
      final lines = <String>[];
      request.headers.forEach((name, values) {
        final masked =
            HttpSecrets.isSensitiveHeader(name) ||
            request.sensitiveHeaders.contains(name.toLowerCase()) ||
            sensitiveHeaders.contains(name.toLowerCase());
        for (final value in values) {
          lines.add('$name: ${masked ? '***' : value}');
        }
      });
      if (lines.isNotEmpty) {
        _log.trace(lines.join('\n'));
      }
    }
    return Stopwatch()..start();
  }

  void _logResponse(int status, Stopwatch? watch) {
    if (watch != null) {
      _log.debug('<--- $status (${watch.elapsedMilliseconds} ms)');
    }
  }

  void _logFailure(String message, Stopwatch? watch) {
    if (watch != null) {
      _log.debug('<--- ERROR $message (${watch.elapsedMilliseconds} ms)');
    }
  }
}

/// The answer to a streamed call ([DefaultRestClient.connect]).
final class StreamedAnswer {
  /// The answer the interceptors see as [response].
  StreamedAnswer(this.response, {this.live});

  /// The status and headers, and the whole body when it was read.
  final HttpResponse response;

  /// The answer whose body is still coming, or `null` when it was read.
  final StreamedHttpResponse? live;
}

final class _Chain implements ClientHttpRequestExecution {
  _Chain(this._interceptors, this._index, this._terminal);

  final List<ClientHttpRequestInterceptor> _interceptors;
  final int _index;
  final Future<HttpResponse> Function(HttpRequest request, List<int>? body)
  _terminal;

  @override
  Future<HttpResponse> execute(HttpRequest request, List<int>? body) =>
      _index < _interceptors.length
      ? _interceptors[_index].intercept(
          request,
          body,
          _Chain(_interceptors, _index + 1, _terminal),
        )
      : _terminal(request, body);
}

/// What every request spec holds and does; the fluent methods are in
/// [_HeadersSpec] and [_BodySpec], which return themselves.
abstract class _RequestSpec {
  _RequestSpec(this.client, this.method);

  final DefaultRestClient client;
  final HttpMethod method;
  Uri? _uri;
  HttpHeaders? _headers;
  Map<String, List<String>>? _cookies;
  Map<String, Object?>? _attributes;
  Object? _body;
  TypeInfo<Object?>? _bodyType;

  HttpHeaders get _ownHeaders => _headers ??= HttpHeaders();

  void _setUri(Object uri, Object? variables) {
    _uri = switch (uri) {
      final String template => client.expand(template, variables),
      final Uri value when value.hasScheme => value,
      final Uri value => client.expand(value.toString(), null),
      final Object? Function(UriBuilder builder) build => switch (build(
        UriBuilder(client.baseUrl ?? '', client.defaultUriVariables),
      )) {
        final Uri built => built,
        final other => throw ArgumentError.value(
          other,
          'uri',
          'The UriBuilder function must return a Uri (call build())',
        ),
      },
      _ => throw ArgumentError.value(
        uri,
        'uri',
        'A URI template (String), a Uri or a function of a UriBuilder',
      ),
    };
  }

  void _addCookie(String name, String value) {
    checkCookie(name, value);
    ((_cookies ??= {})[name] ??= []).add(value);
  }

  void _addHeader(String name, String value) {
    checkHeader(name, value);
    _ownHeaders.add(name, value);
  }

  void _configureHeaders(void Function(HttpHeaders headers) configure) {
    final headers = _ownHeaders;
    configure(headers);
    headers.forEach((name, values) {
      for (final value in values) {
        checkHeader(name, value);
      }
    });
  }

  // The call's own API version: [_clientVersion] until `apiVersion(...)`,
  // `null` for none.
  Object? _apiVersion = _clientVersion;

  static const Object _clientVersion = _ClientVersion();

  // The URL of the request, with the API version of the call (its own,
  // else the client's default) put in, and into [headers].
  Uri _url(HttpHeaders headers) {
    final url = _uri ?? client.expand('', null);
    final version = identical(_apiVersion, _clientVersion)
        ? client.defaultApiVersion
        : _apiVersion;
    return version == null
        ? url
        : client.insertApiVersion(version, url, headers);
  }

  Map<String, Object?> get _ownAttributes => _attributes ??= {};

  // The request's own map: interceptors may change it, and a call without
  // attributes and interceptors allocates none.
  Map<String, Object?> _requestAttributes() => switch (_attributes) {
    final own? => {...own},
    null when client.interceptors.isEmpty => const {},
    null => {},
  };

  // Spring's name.
  // ignore: use_to_and_as_if_applicable
  ResponseSpec retrieve() => _ResponseSpec(this);

  // The request as the spec describes it, before the interceptors.
  HttpRequest _request({Future<void>? abort, Map<String, String>? extra}) {
    final headers = HttpHeaders()..addHeaders(client.defaultHeaders);
    final own = _headers;
    if (own != null) {
      own.names.forEach(headers.remove);
      headers.addHeaders(own);
    }
    if (extra != null) {
      extra.forEach((name, value) {
        if (!headers.contains(name)) {
          headers.set(name, value);
        }
      });
    }
    _setCookies(headers);
    List<int>? bytes;
    StreamingBody? streaming;
    final body = _body;
    if (body != null) {
      final declared = headers.contentType;
      final converter = client.converters
          .where((candidate) => candidate.canWrite(body, declared))
          .firstOrNull;
      if (converter == null) {
        throw RestClientException(
          'No HttpMessageConverter writes ${body.runtimeType} as '
          '[${declared ?? 'no content type'}]',
        );
      }
      final String contentType;
      try {
        // A streaming converter may write it as a stream, read when sent.
        final streamed = converter is StreamingHttpMessageConverter
            ? converter.writeStreaming(body, declared, _bodyType)
            : null;
        if (streamed != null) {
          streaming = streamed.body;
          contentType = streamed.contentType;
        } else {
          final written = converter.write(body, declared, _bodyType);
          bytes = written.bytes;
          contentType = written.contentType;
        }
      } on NonRepeatableBodyException {
        // A stream sent once already: no attempt may follow.
        rethrow;
      } on Object catch (error) {
        throw RestClientException(
          'Cannot write the body (${body.runtimeType}): $error',
          cause: error,
        );
      }
      headers.contentType = contentType;
    }
    return HttpRequest(
      method: method,
      url: _url(headers),
      headers: headers,
      body: bytes,
      streamingBody: streaming,
      readTimeout: client.readTimeout,
      connectTimeout: client.connectTimeout,
      followRedirects: client.followRedirects,
      sensitiveHeaders: client.sensitiveHeaders,
      abort: abort,
      attributes: _requestAttributes(),
    );
  }

  void _setCookies(HttpHeaders headers) {
    final own = _cookies;
    if (client.defaultCookies.isEmpty && own == null) {
      return;
    }
    final all = <String, List<String>>{
      ...client.defaultCookies,
      ...?own,
    };
    headers.set(
      HttpHeaders.cookieHeader,
      [
        for (final MapEntry(key: name, value: values) in all.entries)
          for (final value in values) '$name=$value',
      ].join('; '),
    );
  }

  // Sends the request whole through the interceptors.
  Future<(HttpRequest, HttpResponse)> _exchange() async {
    final request = _request();
    client.checkDeadline(request);
    final response = await client.intercepted(request, client.send);
    return (response.request ?? request, response);
  }

  Future<T> exchange<T>(ExchangeFunction<T> exchange) async {
    final (request, response) = await _exchange();
    return await exchange(
      request,
      ConvertibleClientHttpResponse(response, client.readBody),
    );
  }
}

/// A request without a body: `GET`, `HEAD`, `DELETE`, `OPTIONS`.
final class _HeadersSpec extends _RequestSpec implements RequestHeadersUriSpec {
  _HeadersSpec(super.client, super.method);

  @override
  _HeadersSpec uri(Object uri, [Object? variables]) {
    _setUri(uri, variables);
    return this;
  }

  @override
  _HeadersSpec header(String name, String value) {
    _addHeader(name, value);
    return this;
  }

  @override
  _HeadersSpec headers(void Function(HttpHeaders headers) configure) {
    _configureHeaders(configure);
    return this;
  }

  @override
  _HeadersSpec accept(String mediaTypes) {
    _ownHeaders.set(HttpHeaders.acceptHeader, mediaTypes);
    return this;
  }

  @override
  _HeadersSpec cookie(String name, String value) {
    _addCookie(name, value);
    return this;
  }

  @override
  _HeadersSpec apiVersion(Object? version) {
    _apiVersion = version;
    return this;
  }

  @override
  _HeadersSpec attribute(String name, Object? value) {
    _ownAttributes[name] = value;
    return this;
  }

  @override
  _HeadersSpec attributes(
    void Function(Map<String, Object?> attributes) configure,
  ) {
    configure(_ownAttributes);
    return this;
  }
}

/// What to read from the response of a request spec.
final class _ResponseSpec implements ResponseSpec {
  _ResponseSpec(this.spec);

  final _RequestSpec spec;
  List<StatusHandler>? _handlers;

  DefaultRestClient get client => spec.client;

  @override
  ResponseSpec onStatus(
    bool Function(HttpStatusCode status) predicate,
    RestClientErrorHandler handler,
  ) {
    (_handlers ??= []).add(StatusHandler(predicate, handler));
    return this;
  }

  // Synchronous unless a handler is not: most answers take no handler.
  FutureOr<void> _applyStatusHandlers(
    HttpRequest request,
    HttpResponse response,
  ) {
    final status = response.statusCode;
    for (final handlers in [?_handlers, client.statusHandlers]) {
      for (final handler in handlers) {
        if (handler.predicate(status)) {
          return handler.handler(request, response);
        }
      }
    }
    if (status.isError) {
      throw RestClientResponseException.of(
        response,
        bodyReader: client.readerOf(response),
      );
    }
  }

  @override
  Future<T> body<T>([TypeInfo<T>? type]) async {
    final request = spec._request();
    client.checkDeadline(request);
    final response = await client.intercepted(request, client.send);
    final handled = _applyStatusHandlers(response.request ?? request, response);
    if (handled is Future<void>) {
      await handled;
    }
    return client.readBody(type ?? ClassType<T>(nullable: null is T), response)
        as T;
  }

  @override
  Future<ResponseEntity<T>> toEntity<T>([TypeInfo<T>? type]) async {
    final request = spec._request();
    client.checkDeadline(request);
    final response = await client.intercepted(request, client.send);
    final handled = _applyStatusHandlers(response.request ?? request, response);
    if (handled is Future<void>) {
      await handled;
    }
    final body = client.readBody(
      (type ?? ClassType<T>(nullable: true)).asNullable(),
      response,
    ) as T?;
    return ResponseEntity<T>(
      response.statusCode,
      body: body,
      headers: response.headers,
    );
  }

  @override
  Future<ResponseEntity<void>> toBodilessEntity() async {
    final request = spec._request();
    client.checkDeadline(request);
    final response = await client.intercepted(request, client.send);
    final handled = _applyStatusHandlers(response.request ?? request, response);
    if (handled is Future<void>) {
      await handled;
    }
    return ResponseEntity<void>(
      response.statusCode,
      headers: response.headers,
    );
  }

  // One streamed request through the interceptors: the interceptors see
  // the status and headers (and the whole body of an error), the stream
  // gets the body. An interceptor may send the request again, or fail: an
  // answer that is not the one returned is closed, also one that comes
  // after it (the slower of two requests sent at once).
  Future<StreamedHttpResponse> _connect(
    _Cancellation cancellation, {
    Map<String, String>? extra,
    bool keepStatus = false,
  }) async {
    final request = spec._request(abort: cancellation.attempt(), extra: extra);
    if (cancellation.isCancelled) {
      throw const _StreamCancelled();
    }
    client.checkDeadline(request);
    final live = Map<HttpResponse, StreamedHttpResponse>.identity();
    var settled = false;
    final HttpResponse response;
    try {
      response = await client.intercepted(request, (request, body) async {
        final answer = await client.connect(request, body);
        if (answer.live case final streamed?) {
          if (settled) {
            _close(streamed);
          } else {
            live[answer.response] = streamed;
          }
        }
        return answer.response;
      });
    } on Object {
      live.values.forEach(_close);
      rethrow;
    } finally {
      settled = true;
    }
    final returned = live.remove(response);
    live.values.forEach(_close);
    if (returned != null) {
      return returned;
    }
    // An interceptor answered by itself: its response is the stream.
    if (!response.isSuccess) {
      await _applyStatusHandlers(response.request ?? request, response);
      // A handler let the status through: an entity keeps it (a 304 for a
      // cache), a stream of the body ends.
      if (keepStatus) {
        return StreamedHttpResponse(
          response.statusCode,
          headers: response.headers,
          body: Stream.value(response.bodyBytes),
          request: response.request ?? request,
        );
      }
      return StreamedHttpResponse(
        HttpStatus.noContent,
        body: const Stream.empty(),
        request: response.request ?? request,
      );
    }
    return StreamedHttpResponse(
      response.statusCode,
      headers: response.headers,
      body: Stream.value(response.bodyBytes),
      request: response.request ?? request,
    );
  }

  static void _close(StreamedHttpResponse response) =>
      response.discard().ignore();

  @override
  EventStream<T> eventStream<T>({TypeInfo<T>? type, SseReconnect? reconnect}) {
    final target = type ?? ClassType<T>(nullable: null is T);
    final rules = reconnect ?? _defaultReconnect(spec.method);
    return EventStream<T>(() {
      final cancellation = _Cancellation();
      final events = connectServerSentEvents(
        (lastEventId) => _connect(
          cancellation,
          extra: {
            HttpHeaders.acceptHeader: MediaType.textEventStream,
            HttpHeaders.cacheControlHeader: 'no-cache',
            'Last-Event-ID': ?lastEventId,
          },
        ),
        reconnect: SseReconnect(
          enabled: rules.enabled,
          delay: rules.delay,
          maxAttempts: rules.maxAttempts,
          retryIf: (error) => rules.retryIf(
            error is ResourceAccessException && error.cause != null
                ? error.cause!
                : error,
          ),
        ),
      );
      return _cancellable(events, cancellation).transform(
        StreamTransformer<
          ServerSentEvent<String>,
          ServerSentEvent<T>
        >.fromHandlers(
          handleData: (event, sink) {
            if (target.type == String) {
              sink.add(event.withData<T>(event.data as T));
              return;
            }
            if (event.data.isEmpty) {
              return;
            }
            try {
              final value = client.readBytes(
                target,
                utf8.encode(event.data),
                MediaType.applicationJson,
              );
              sink.add(event.withData<T>(value as T));
            } on Object catch (error, stackTrace) {
              sink.addError(error, stackTrace);
            }
          },
        ),
      );
    });
  }

  // Only a safe method reconnects by itself: another one would do its work
  // again (a model's answer generated twice). QUERY is safe (RFC 10008).
  static SseReconnect _defaultReconnect(HttpMethod method) => switch (method) {
    HttpMethod.get ||
    HttpMethod.head ||
    HttpMethod.options ||
    HttpMethod.trace ||
    HttpMethod.query => const SseReconnect(),
    _ => SseReconnect.never,
  };

  @override
  Future<ResponseEntity<Stream<List<int>>>> toEntityStream() async {
    final response = await _connect(_Cancellation(), keepStatus: true);
    return ResponseEntity<Stream<List<int>>>(
      response.statusCode,
      headers: response.headers,
      body: response.body,
    );
  }

  @override
  Stream<List<int>> bodyStream() {
    final cancellation = _Cancellation();
    StreamSubscription<List<int>>? body;
    late final StreamController<List<int>> out;
    out = StreamController<List<int>>(
      onListen: () async {
        final StreamedHttpResponse response;
        try {
          response = await _connect(cancellation);
        } on Object catch (error, stackTrace) {
          if (!cancellation.isCancelled) {
            out.addError(error, stackTrace);
            unawaited(out.close());
          }
          return;
        }
        if (cancellation.isCancelled) {
          unawaited(response.discard());
          return;
        }
        body = response.body.listen(
          out.add,
          onError: out.addError,
          onDone: out.close,
        );
        if (out.isPaused) {
          body?.pause();
        }
      },
      onPause: () => body?.pause(),
      onResume: () => body?.resume(),
      onCancel: () {
        cancellation.cancel();
        return body?.cancel();
      },
    );
    return out.stream;
  }

  // [events] whose cancellation also gives up a connection still opening.
  static Stream<ServerSentEvent<String>> _cancellable(
    Stream<ServerSentEvent<String>> events,
    _Cancellation cancellation,
  ) {
    StreamSubscription<ServerSentEvent<String>>? source;
    late final StreamController<ServerSentEvent<String>> out;
    out = StreamController<ServerSentEvent<String>>(
      sync: true,
      onListen: () => source = events.listen(
        out.add,
        onError: out.addError,
        onDone: out.close,
      ),
      onPause: () => source?.pause(),
      onResume: () => source?.resume(),
      onCancel: () {
        cancellation.cancel();
        return source?.cancel();
      },
    );
    return out.stream;
  }
}

/// A request with a body.
final class _BodySpec extends _RequestSpec implements RequestBodyUriSpec {
  _BodySpec(super.client, super.method);

  @override
  _BodySpec uri(Object uri, [Object? variables]) {
    _setUri(uri, variables);
    return this;
  }

  @override
  _BodySpec header(String name, String value) {
    _addHeader(name, value);
    return this;
  }

  @override
  _BodySpec headers(void Function(HttpHeaders headers) configure) {
    _configureHeaders(configure);
    return this;
  }

  @override
  _BodySpec accept(String mediaTypes) {
    _ownHeaders.set(HttpHeaders.acceptHeader, mediaTypes);
    return this;
  }

  @override
  _BodySpec cookie(String name, String value) {
    _addCookie(name, value);
    return this;
  }

  @override
  _BodySpec apiVersion(Object? version) {
    _apiVersion = version;
    return this;
  }

  @override
  _BodySpec attribute(String name, Object? value) {
    _ownAttributes[name] = value;
    return this;
  }

  @override
  _BodySpec attributes(
    void Function(Map<String, Object?> attributes) configure,
  ) {
    configure(_ownAttributes);
    return this;
  }

  @override
  _BodySpec contentType(String mediaType) {
    _ownHeaders.contentType = mediaType;
    return this;
  }

  @override
  _BodySpec body(Object? body, [TypeInfo<Object?>? type]) {
    if (body != null &&
        (method == HttpMethod.get || method == HttpMethod.head)) {
      throw ArgumentError.value(
        body,
        'body',
        'A ${method.value} request has no body (a browser refuses one)',
      );
    }
    _body = body;
    _bodyType = type;
    return this;
  }
}

/// Whether the listener of a streamed answer has left: a request not sent
/// yet is not sent, and the one waiting for its response is given up
/// through `HttpRequest.abort`.
final class _Cancellation {
  Completer<void>? _waiting;

  bool isCancelled = false;

  Future<void> attempt() => (_waiting = Completer<void>()).future;

  void cancel() {
    isCancelled = true;
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null && !waiting.isCompleted) {
      waiting.complete();
    }
  }
}

/// A request that was not sent because the listener had left.
final class _StreamCancelled implements Exception {
  const _StreamCancelled();

  @override
  String toString() => 'the stream was cancelled before its request';
}

/// The API version of a call that has not set its own: the client's
/// default.
final class _ClientVersion {
  const _ClientVersion();
}
