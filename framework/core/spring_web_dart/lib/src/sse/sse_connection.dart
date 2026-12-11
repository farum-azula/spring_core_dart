import 'dart:async';

import 'package:spring_web_dart/src/client/http_transport.dart';
import 'package:spring_web_dart/src/client/rest/rest_client_exception.dart';
import 'package:spring_web_dart/src/client/streamed_http_response.dart';
import 'package:spring_web_dart/src/http_status.dart';
import 'package:spring_web_dart/src/media_type.dart';
import 'package:spring_web_dart/src/sse/server_sent_event.dart';
import 'package:spring_web_dart/src/sse/sse_decoder.dart';

/// The reconnection rules of an event stream: whether, after how long and
/// how many times it connects again when its connection ends or breaks.
///
/// An event stream is meant to last, but connections drop: a proxy times
/// out, the phone changes networks, the server restarts. A browser's
/// `EventSource` reconnects by itself, and so does
/// [connectServerSentEvents], following these rules. It waits [delay], or
/// the delay the server sent in a `retry:` field, and sends the last event
/// id in `Last-Event-ID` so the server can resume.
///
/// A `RestClient` call takes one (the `reconnect` of
/// `retrieve().eventStream`); an HTTP service method that returns an
/// `EventStream<T>` uses the defaults. You write one when you call
/// [connectServerSentEvents] yourself.
///
/// ```dart
/// // Retry quickly, but give up after five connections in a row that
/// // bring no event.
/// const SseReconnect(delay: Duration(seconds: 1), maxAttempts: 5);
///
/// // A one-shot stream: it ends with its first connection.
/// SseReconnect.never;
/// ```
///
/// Spring (Java): no built-in reconnection; the usual way is
/// `Flux.retryWhen(Retry.fixedDelay(...))` on a `WebClient` stream.
final class SseReconnect {
  /// Rules that reconnect when [enabled] (the default), after [delay]
  /// (3 seconds by default). [maxAttempts] limits the connections in a row
  /// that bring no event (`null`, the default: no limit). [retryIf] picks
  /// the errors worth another try; by default only an
  /// [HttpTransportException] that [HttpTransportException.isRetryable],
  /// that is a network failure or a timeout.
  const SseReconnect({
    this.enabled = true,
    this.delay = const Duration(seconds: 3),
    this.maxAttempts,
    this.retryIf = _isTransportError,
  });

  /// Rules that never reconnect: the stream ends when its first connection
  /// ends, and fails with its error.
  static const never = SseReconnect(enabled: false);

  /// Whether to reconnect at all. When `false` the other fields do not
  /// matter.
  final bool enabled;

  /// The wait before connecting again. Once the server has sent a
  /// `retry:` field, its value is used instead.
  final Duration delay;

  /// How many connections in a row may end without bringing an event
  /// before the stream gives up and ends (with the last error, if there
  /// was one). The first connection counts, and any event with data
  /// starts the count again. `null` for no limit.
  final int? maxAttempts;

  /// Decides whether a failure is worth another try. An error it rejects
  /// ends the stream with that error, such as a `4xx` that `connect`
  /// turned into an exception. A connection that simply ends is always
  /// retried.
  final bool Function(Object error) retryIf;

  static bool _isTransportError(Object error) =>
      error is HttpTransportException && error.isRetryable;
}

/// Reads server-sent events from an HTTP endpoint as one stream that
/// survives lost connections: when a connection ends or breaks, it opens
/// a new one and goes on.
///
/// This is the client side of an event stream, the job a browser's
/// `EventSource` does. `RestClient` uses it for `eventStream`, and so do
/// HTTP service methods that return an `EventStream<T>`, so applications
/// rarely call it. Call it to read an
/// event stream with a bare [HttpTransport].
///
/// [connect] opens one connection. It gets the id of the last event
/// received (`null` the first time) to send as `Last-Event-ID`, and
/// returns the response with its headers. It throws if the server
/// refused; the error is then retried or not as [reconnect] decides.
/// A non-2xx status is not checked here, so [connect] must throw for it.
///
/// Then:
///
/// - A `204 No Content` response ends the stream: the server's way to say
///   "stop", as for `EventSource`.
/// - Any other response must be `text/event-stream` (in any case, with
///   any parameters). One that is not (a page that answered in the
///   server's place, a proxy's or a captive portal's; JSON of a server
///   that ignored the request for a stream; no body) ends the stream with
///   the error [ifNotEventStream] makes of it, by default an
///   [UnknownContentTypeException] naming the call, the status and the
///   content type. Its body is not read. Such an answer is the server's,
///   so the stream never reconnects after it, whatever [reconnect] says,
///   as an `EventSource` fails its connection.
/// - A connection that ends, or fails with an error [reconnect] accepts,
///   is opened again after the delay, up to the limit of [reconnect].
/// - Blocks without `data:` (heartbeat comments, a lone `retry:`) update
///   the last id and the delay but are not emitted.
/// - [onReconnect] is told about every retry, with the error (or `null`
///   for a connection that ended), the delay and the attempt number, for
///   example to log it.
///
/// Nothing happens until the stream is listened to; cancelling the
/// subscription closes the connection and stops reconnecting.
///
/// ```dart
/// // `transport` is the application's `HttpTransport` bean.
/// Stream<ServerSentEvent<String>> orderEvents() =>
///     connectServerSentEvents((lastEventId) async {
///       final response = await transport.stream(HttpRequest(
///         method: HttpMethod.get,
///         url: Uri.parse('https://api.neon.books/orders/events'),
///         headers: HttpHeaders({
///           'Accept': MediaType.textEventStream,
///           // Resume after the last event seen before the drop.
///           if (lastEventId != null) 'Last-Event-ID': lastEventId,
///         }),
///       ));
///       if (!response.isSuccess) {
///         // Not a network failure: the stream ends with this error.
///         throw StateError((await response.read()).bodyText);
///       }
///       return response;
///     });
///
/// // Each listener of `orders` opens its own connection.
/// final orders = EventStream<String>(orderEvents);
/// ```
///
/// Spring (Java): no single call.
/// `WebClient.get().retrieve().bodyToFlux(ServerSentEvent.class)` reads
/// the events, and `retryWhen` on the `Flux` reconnects.
Stream<ServerSentEvent<String>> connectServerSentEvents(
  Future<StreamedHttpResponse> Function(String? lastEventId) connect, {
  SseReconnect reconnect = const SseReconnect(),
  void Function(Object? error, Duration delay, int attempt)? onReconnect,
  Object Function(StreamedHttpResponse response) ifNotEventStream =
      _unknownContentType,
}) {
  late final StreamController<ServerSentEvent<String>> out;
  StreamSubscription<ServerSentEvent<String?>>? current;
  Timer? timer;
  var cancelled = false;
  String? lastEventId;
  var delay = reconnect.delay;
  var attempts = 0;

  void finish([Object? error, StackTrace? stackTrace]) {
    if (cancelled || out.isClosed) {
      return;
    }
    if (error != null) {
      out.addError(error, stackTrace);
    }
    unawaited(out.close());
  }

  late void Function() open;

  // The connection ended ([error] == null) or failed: try again or stop.
  void retry([Object? error, StackTrace? stackTrace]) {
    if (cancelled) {
      return;
    }
    attempts++;
    final max = reconnect.maxAttempts;
    final again =
        reconnect.enabled &&
        (error == null || reconnect.retryIf(error)) &&
        (max == null || attempts < max);
    if (!again) {
      finish(error, stackTrace);
      return;
    }
    onReconnect?.call(error, delay, attempts);
    timer = Timer(delay, open);
  }

  open = () async {
    if (cancelled) {
      return;
    }
    final StreamedHttpResponse response;
    try {
      response = await connect(lastEventId);
    } on Object catch (error, stackTrace) {
      retry(error, stackTrace);
      return;
    }
    if (cancelled) {
      unawaited(response.discard());
      return;
    }
    if (response.statusCode == HttpStatus.noContent) {
      unawaited(response.discard());
      finish();
      return;
    }
    if (!_isEventStream(response.headers.contentType)) {
      unawaited(response.discard());
      final Object error;
      try {
        error = ifNotEventStream(response);
      } on Object catch (failure, stackTrace) {
        finish(failure, stackTrace);
        return;
      }
      finish(error, StackTrace.current);
      return;
    }
    // Kept in `current`, which onCancel cancels.
    // ignore: cancel_subscriptions
    final subscription = current = response.body
        .transform(const SseDecoder())
        .listen(
          (event) {
            if (event.id case final id?) {
              lastEventId = id;
            }
            if (event.retry case final retry?) {
              delay = retry;
            }
            if (event.data case final data?) {
              attempts = 0;
              out.add(event.withData<String>(data));
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            current = null;
            retry(error, stackTrace);
          },
          onDone: () {
            current = null;
            retry();
          },
          cancelOnError: true,
        );
    if (out.isPaused) {
      subscription.pause();
    }
  };

  out = StreamController<ServerSentEvent<String>>(
    onListen: open,
    onPause: () => current?.pause(),
    onResume: () => current?.resume(),
    onCancel: () async {
      cancelled = true;
      timer?.cancel();
      await current?.cancel();
    },
  );
  return out.stream;
}

// Whether [contentType] is text/event-stream, in any case and with any
// parameters (`text/event-stream; charset=utf-8`).
bool _isEventStream(String? contentType) {
  if (contentType == null) {
    return false;
  }
  final semicolon = contentType.indexOf(';');
  final type = semicolon < 0
      ? contentType
      : contentType.substring(0, semicolon);
  return type.trim().toLowerCase() == MediaType.textEventStream;
}

// The error of a successful answer that is not an event stream: the call,
// the status, the content type and the size the server announced, never
// the body, which is not read.
UnknownContentTypeException _unknownContentType(
  StreamedHttpResponse response,
) {
  final request = response.request;
  final call = request == null
      ? ''
      : ' of ${request.method.value} ${_withoutQuery(request.url)}';
  final length = response.headers.contentLength;
  return UnknownContentTypeException(
    'The response$call (${response.statusCode}) is no event stream: its '
    'content type is [${response.headers.contentType ?? 'none'}]'
    '${length < 0 ? '' : ', $length bytes'}, where '
    '[${MediaType.textEventStream}] was asked for: a page that answered in '
    "the server's place (a proxy's, a captive portal's) or a server that "
    'ignored the request for a stream',
    statusCode: response.statusCode,
    headers: response.headers,
    request: request,
  );
}

// [url] as a message shows it: without its user-info, which may hold a
// password, and without its query, which may hold a token.
String _withoutQuery(Uri url) {
  var text = '$url';
  if (url.userInfo.isNotEmpty) {
    text = text.replaceFirst('//${url.userInfo}@', '//');
  }
  final question = text.indexOf('?');
  return question < 0 ? text : text.substring(0, question);
}
