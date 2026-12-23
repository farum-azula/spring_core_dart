import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_web_dart/src/client/streaming_body.dart';
import 'package:spring_web_dart/src/http_headers.dart';
import 'package:spring_web_dart/src/http_method.dart';
import 'package:spring_web_dart/src/http_secrets.dart';

/// One outgoing HTTP request, complete and ready to send: method, URL,
/// headers, body (bytes or a stream) and timeouts.
///
/// It is what an `HttpTransport` sends. `RestClient` builds one for every
/// call (an HTTP service client's too), so most applications never create
/// it.
/// You write one when you call a transport directly, or when you
/// implement a transport and read it.
///
/// There are two timeouts, both off by default. [readTimeout] is the
/// longest wait for data: for the response to start, then between two
/// chunks of the body. It is an idle timeout, the read timeout of
/// Spring's clients (`SO_TIMEOUT`). [timeout] is a deadline for the whole
/// exchange, however steadily the data arrives.
///
/// ```dart
/// // `transport` is the application's `HttpTransport` bean.
/// final request = HttpRequest(
///   method: HttpMethod.post,
///   url: Uri.parse('https://api.neon.books/books'),
///   headers: HttpHeaders({
///     HttpHeaders.contentTypeHeader: MediaType.applicationJson,
///   }),
///   body: utf8.encode('{"isbn":"1"}'),
///   // Fail if the server goes quiet for a minute.
///   readTimeout: const Duration(seconds: 60),
/// );
/// final response = await transport.send(request);
/// ```
///
/// A large body goes as a [streamingBody] instead, read while it is sent:
///
/// ```dart
/// final file = File('backup.tar');
/// await transport.send(HttpRequest(
///   method: HttpMethod.put,
///   url: Uri.parse('https://storage.neon.books/backups/1'),
///   streamingBody: StreamingBody.repeatable(
///     file.openRead,
///     length: file.lengthSync(),
///   ),
/// ));
/// ```
///
/// Spring (Java): `ClientHttpRequest`, which a factory creates and which
/// then sends itself:
/// ```java
/// ClientHttpRequest request = factory.createRequest(uri, HttpMethod.POST);
/// request.getHeaders().setContentType(MediaType.APPLICATION_JSON);
/// request.getBody().write(json);
/// ClientHttpResponse response = request.execute();
/// ```
final class HttpRequest {
  /// A request for [method] on [url]. Without [headers] it starts with an
  /// empty, writable set. [timeout] covers sending the request and reading
  /// the whole response; [readTimeout] covers each wait for data. Both
  /// are `null` (no limit) by default, and redirects are followed.
  /// [connectTimeout] limits opening the connection. [abort]
  /// lets the caller give the request up while it waits for the response.
  /// [attributes] are for the code around the request, never sent.
  /// [body] and [streamingBody] are the two kinds of body: give one at
  /// most (an [ArgumentError] otherwise).
  HttpRequest({
    required this.method,
    required this.url,
    HttpHeaders? headers,
    this.body,
    this.streamingBody,
    this.timeout,
    this.readTimeout,
    this.connectTimeout,
    this.followRedirects = true,
    this.sensitiveHeaders = const {},
    this.abort,
    this.attributes = const {},
  }) : headers = headers ?? HttpHeaders() {
    if (body != null && streamingBody != null) {
      throw ArgumentError(
        'A request has bytes (body) or a stream (streamingBody), not both',
      );
    }
  }

  /// The HTTP method, such as [HttpMethod.get].
  final HttpMethod method;

  /// The full URL, query string included: transports send it as it is.
  final Uri url;

  /// The request headers. They can still be changed until the request is
  /// sent. A transport sets `Content-Length` from the body itself.
  final HttpHeaders headers;

  /// The body bytes, or `null` for no body or a [streamingBody].
  final List<int>? body;

  /// The body as a stream read while it is sent (a large upload), or
  /// `null` for no body or one in [body]. A transport sends it with
  /// `Content-Length` when its length is known, else in chunks, and
  /// never gathers it in memory; a transport that wraps another passes it
  /// on as it is. One made from a stream is sent once: a second attempt
  /// fails with a [NonRepeatableBodyException].
  ///
  /// Spring (Java): `StreamingHttpOutputMessage.setBody(Body)`.
  final StreamingBody? streamingBody;

  /// Whether the request has a body, of either kind.
  bool get hasBody => body != null || streamingBody != null;

  /// The deadline for the whole exchange, from sending the request to the
  /// last byte of the response; `null` for none. A transport that runs out
  /// of it throws an `HttpTransportException` with `isTimeout` set.
  final Duration? timeout;

  /// The longest wait for data: for the status and headers after the
  /// request was sent, then between two chunks of the body. It is an idle
  /// timeout, not a deadline: a slow download that keeps sending data
  /// never runs out of it. `null` for none.
  final Duration? readTimeout;

  /// The longest wait for the connection to open, for this request only;
  /// `null`: the transport's own connect timeout. On `dart:io` the
  /// transport's timeout still applies too, so this one can only be
  /// shorter in effect; `fetch` has no connect timeout and ignores it.
  final Duration? connectTimeout;

  /// Whether the transport follows redirects (a `3xx` with `Location`) by
  /// itself; `true` by default. When `false`, the `3xx` response is
  /// returned (in a browser: an opaque response with status 0). Spring
  /// Boot's `spring.http.clients.redirects`.
  final bool followRedirects;

  /// More headers, in lower case, that carry a credential: a redirect to
  /// another origin drops them, with those of
  /// `HttpSecrets.isSensitiveHeader` (a `RestClientBuilder`'s
  /// `sensitiveHeaders`). In a browser, which hides the target of a
  /// redirect, a request with one of them fails on a redirect instead.
  final Set<String> sensitiveHeaders;

  /// Completes when the caller no longer wants the response, or `null`
  /// when it always waits for it. A transport that is still waiting for
  /// the status and headers then gives the request up: it closes the
  /// connection, so the server stops working on an answer nobody reads,
  /// and fails with an `HttpTransportException`. Once the headers have
  /// arrived it has no effect: cancel the subscription of the streamed
  /// body instead.
  ///
  /// Without it a caller that stops waiting (a stream cancelled before
  /// its first byte) would leave the request running until the server
  /// answers. It must not complete with an error. A transport that does
  /// not know it ignores it, so the caller still drops a response that
  /// arrives late.
  ///
  /// ```dart
  /// final gaveUp = Completer<void>();
  /// final answer = transport.stream(
  ///   HttpRequest(method: HttpMethod.get, url: url, abort: gaveUp.future),
  /// );
  /// // The user closed the page before the server answered.
  /// gaveUp.complete();
  /// ```
  ///
  /// In a browser this is the `signal` of `fetch`, an `AbortSignal`.
  final Future<void>? abort;

  /// Values attached to the request for the code that handles it on the
  /// way out, never sent: a `RestClient` call's `attribute(name, value)`
  /// and its annotations (`@ClientRegistrationId` names the OAuth2
  /// registration whose token an interceptor adds). Empty and read-only
  /// by default; a `RestClient` gives each request its own map, which its
  /// interceptors may change.
  ///
  /// Spring (Java): `HttpRequest.getAttributes()`.
  final Map<String, Object?> attributes;

  /// The attribute that holds [maxResponseBytes], an `int` or a `DataSize`.
  static const String maxResponseBytesAttribute = 'http.max-response-bytes';

  /// The most bytes of the response `HttpTransport.send` reads into
  /// memory, or `null` for no limit (an attribute that is not set, or a
  /// negative number). A larger 2xx response fails with a
  /// [DataBufferLimitException] as soon as that is known (from its
  /// `Content-Length`, else from the bytes read), and its connection is
  /// closed. The body of any other status is cut there, so an endless
  /// error page still gives its status. `HttpTransport.stream` has no
  /// limit: its caller reads the body chunk by chunk.
  ///
  /// It is an attribute of the request, so a `RestClient` call sets it for
  /// itself, and every copy of the request keeps it:
  ///
  /// ```dart
  /// final logo = await client
  ///     .get()
  ///     .uri('https://cdn.neon.books/logo.png')
  ///     .attribute(HttpRequest.maxResponseBytesAttribute, 1024 * 1024)
  ///     .retrieve()
  ///     .body<Uint8List>();
  /// ```
  ///
  /// A transport of your own that ignores it reads any body whole; one that
  /// answers `send` with `StreamedHttpResponse.read` keeps to it.
  ///
  /// Spring (Java): the `maxInMemorySize` of a `WebClient`'s codecs.
  int? get maxResponseBytes => switch (attributes[maxResponseBytesAttribute]) {
    final int bytes when bytes >= 0 => bytes,
    final DataSize size when !size.isNegative => size.toBytes(),
    _ => null,
  };

  /// This request with [headers] instead of its own, everything else kept.
  /// A transport that wraps another and changes the headers uses it, so
  /// that what the request says about them ([sensitiveHeaders]) stays.
  HttpRequest withHeaders(HttpHeaders headers) => HttpRequest(
    method: method,
    url: url,
    headers: headers,
    body: body,
    streamingBody: streamingBody,
    timeout: timeout,
    readTimeout: readTimeout,
    connectTimeout: connectTimeout,
    followRedirects: followRedirects,
    sensitiveHeaders: sensitiveHeaders,
    abort: abort,
    attributes: attributes,
  );

  /// This request with another body, bytes ([body]) or a stream
  /// ([streamingBody]) or none, everything else kept: for code that wraps
  /// a transport and passes the body on changed (counted, read whole).
  HttpRequest withBody({List<int>? body, StreamingBody? streamingBody}) =>
      HttpRequest(
        method: method,
        url: url,
        headers: headers,
        body: body,
        streamingBody: streamingBody,
        timeout: timeout,
        readTimeout: readTimeout,
        connectTimeout: connectTimeout,
        followRedirects: followRedirects,
        sensitiveHeaders: sensitiveHeaders,
        abort: abort,
        attributes: attributes,
      );

  /// The method and the URL, its password and secret query parameters
  /// masked ([HttpSecrets.maskedUrl]): it is part of error messages.
  @override
  String toString() => '${method.value} ${HttpSecrets.maskedUrl(url)}';
}
