import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:spring_core_dart/src/core/io/page_instead_of_file.dart';
import 'package:spring_core_dart/src/core/io/url_fetcher.dart';
import 'package:spring_core_dart/src/core/io/url_redirects.dart';
import 'package:spring_core_dart/src/core/secret_names.dart';

/// The network access of `UrlResource` and of the config data loader on
/// the web and the JavaScript platforms (node, Deno, Supabase's Edge
/// Runtime, Cloudflare Workers), through the platform's `fetch`.
///
/// Internal: the same functions, with the same answers, as the `dart:io`
/// variant: a status of 400 or above fails a read, an HTML page fails a
/// property file, a `HEAD` rejected with 405 or 501 is asked again as a
/// `GET`, a 404, a 410 or no answer is a missing resource. The credentials
/// of a URL (`https://user:password@host/...`) are sent as Basic
/// authentication, as `HttpClient` sends them; `fetch` refuses a URL that
/// carries them. A failure is an [Exception] naming the URL, its password
/// and secret query parameters masked.
abstract final class UrlAccess {
  /// The answer to [request], whatever its status: the body read for a
  /// `GET` below 300, discarded otherwise. Throws when the server gives no
  /// answer, or none within [timeout]. An edge runtime follows redirects
  /// as [UrlRedirects] says; a browser follows them itself, and keeps
  /// `Authorization` and cookies from another origin and an `http`
  /// address from an `https` page (a header of an application's
  /// configuration is no secret there: the browser has the configuration).
  /// A browser checks certificates itself, so [UrlRequest.allowInsecure]
  /// changes nothing there.
  static Future<UrlAnswer> exchange(
    UrlRequest request, {
    required Duration timeout,
  }) async {
    final browser = globalContext.has('document');
    final signal = _timeoutSignal(timeout.inMilliseconds);
    var url = request.url;
    var sent = request.headers;
    for (var count = 1; ; count++) {
      final response = await _request(
        url,
        request.method,
        extra: sent,
        redirect: browser ? 'follow' : 'manual',
        signal: signal,
      );
      final status = response.status;
      final next = browser
          ? null
          : UrlRedirects.next(
              url,
              status,
              response.headers.get('location'),
              count: count,
              allowInsecure: request.allowInsecure,
            );
      if (next != null) {
        await _discard(response);
        sent = UrlRedirects.headers(url, next, sent);
        url = next;
        continue;
      }
      final answer = await _answer(url, request, response);
      return answer;
    }
  }

  static Future<UrlAnswer> _answer(
    Uri url,
    UrlRequest request,
    _Response response,
  ) async {
    final method = request.method;
    final status = response.status;
    final headers = <String, String>{};
    response.headers.forEach(
      ((String value, String name) {
        headers[name] = value;
      }).toJS,
    );
    if (method != 'GET' || status >= 300) {
      await _discard(response);
      return UrlAnswer(status: status, headers: headers);
    }
    final body = response.body;
    if (request.maxBytes == null || body == null) {
      final JSArrayBuffer whole;
      try {
        whole = await response.arrayBuffer().toDart;
      } on Object catch (error) {
        throw _noAnswer(url, error);
      }
      return UrlAnswer(
        status: status,
        headers: headers,
        bytes: whole.toDart.asUint8List(),
      );
    }
    final length = headers.containsKey('content-encoding')
        ? null
        : int.tryParse(headers['content-length'] ?? '');
    try {
      request.checkSize(length ?? 0);
    } on DataBufferLimitException {
      await _discard(response);
      rethrow;
    }
    final Uint8List bytes;
    try {
      bytes = await request.readBody(_chunks(body));
    } on DataBufferLimitException {
      rethrow;
    } on Object catch (error) {
      throw _noAnswer(url, error);
    }
    return UrlAnswer(status: status, headers: headers, bytes: bytes);
  }

  // The chunks of [body] as they arrive; the download stops when the
  // reading does (a limit reached).
  static Stream<List<int>> _chunks(_Body body) async* {
    final reader = body.getReader();
    var done = false;
    try {
      while (true) {
        final chunk = await reader.read().toDart;
        if (chunk.done) {
          done = true;
          return;
        }
        final value = chunk.value;
        if (value != null) {
          yield value.toDart;
        }
      }
    } finally {
      if (!done) {
        try {
          await reader.cancel().toDart;
        } on Object {
          // The stream is gone already.
        }
      }
    }
  }

  /// The failure of a read of [url] that the server answered with
  /// [status], naming the URL, its password masked.
  static Exception failure(Uri url, int status) => _UrlAccessException(
    'Cannot read URL [${SecretNames.maskedUrl('$url')}]: HTTP $status'
    '${UrlRedirects.notFollowed(status)}',
  );

  /// The failure of [url] read as a property file for [reason]
  /// ([PageInsteadOfFile]).
  static Exception notAPropertyFile(Uri url, String reason) =>
      _UrlAccessException(
        'Cannot read URL [${SecretNames.maskedUrl('$url')}] as a property '
        'file: $reason',
      );

  /// The body of a GET request to [url]. A status of 400 or above throws.
  static Future<Uint8List> readUrl(Uri url) async {
    final answer = await getUrl(url);
    return answer.bytes;
  }

  /// The answer to a GET request to [url]: its status, its `Content-Type`
  /// (`null` when it has none) and its body. A status of 400 or above
  /// throws, the body discarded, never read.
  static Future<({int status, String? contentType, Uint8List bytes})> getUrl(
    Uri url,
  ) async {
    final response = await _request(url, 'GET');
    final status = response.status;
    if (status >= 400) {
      await _discard(response);
      throw _UrlAccessException(
        'Cannot read URL [${SecretNames.maskedUrl('$url')}]: HTTP $status',
      );
    }
    final JSArrayBuffer body;
    try {
      body = await response.arrayBuffer().toDart;
    } on Object catch (error) {
      throw _noAnswer(url, error);
    }
    return (
      status: status,
      contentType: response.headers.get('content-type'),
      bytes: body.toDart.asUint8List(),
    );
  }

  /// The body of [url] read as a property file (`.properties` or YAML):
  /// as [readUrl], and an answer that is an HTML page
  /// ([PageInsteadOfFile]) throws, naming the URL, the status, the
  /// `Content-Type` and the size, never the body.
  static Future<Uint8List> readPropertyFileUrl(Uri url) async {
    final answer = await getUrl(url);
    final reason = PageInsteadOfFile.reason(
      status: answer.status,
      contentType: answer.contentType,
      size: answer.bytes.length,
    );
    if (reason != null) {
      throw _UrlAccessException(
        'Cannot read URL [${SecretNames.maskedUrl('$url')}] as a property '
        'file: $reason',
      );
    }
    return answer.bytes;
  }

  /// The status [url] answers: a `HEAD` request, repeated as a `GET` when
  /// the server rejects `HEAD` with 405 or 501, redirects followed. The
  /// body of the answer is discarded, never read. Throws when the server
  /// gives no answer.
  static Future<int> urlStatus(Uri url) async {
    var response = await _request(url, 'HEAD');
    await _discard(response);
    if (response.status == 405 || response.status == 501) {
      response = await _request(url, 'GET');
      await _discard(response);
    }
    return response.status;
  }

  /// Whether [url] is there to be read: `false` when it answers 404 or 410
  /// or gives no answer at all; `true` for any other status, an error
  /// status included, so that the read then fails with that status.
  static Future<bool> urlExists(Uri url) async {
    try {
      final status = await urlStatus(url);
      return status != 404 && status != 410;
    } on _UrlAccessException {
      return false;
    }
  }

  static Future<_Response> _request(
    Uri url,
    String method, {
    Map<String, String> extra = const {},
    String redirect = 'follow',
    JSObject? signal,
  }) async {
    final headers = JSObject();
    for (final MapEntry(:key, :value) in extra.entries) {
      headers[key.toLowerCase()] = value.toJS;
    }
    final credentials = url.userInfo;
    if (credentials.isNotEmpty && !headers.has('authorization')) {
      final token = base64Encode(utf8.encode(credentials));
      headers['authorization'] = 'Basic $token'.toJS;
    }
    final target = credentials.isEmpty ? url : url.replace(userInfo: '');
    final init = _RequestInit(
      method: method,
      redirect: redirect,
      headers: headers,
    );
    if (signal != null) {
      init['signal'] = signal;
    }
    try {
      final response = await _fetch('$target', init).toDart;
      return response;
    } on Object catch (error) {
      throw _noAnswer(url, error);
    }
  }

  static Future<void> _discard(_Response response) async {
    final body = response.body;
    if (body == null) {
      return;
    }
    try {
      await body.cancel().toDart;
    } on Object {
      return;
    }
  }

  static _UrlAccessException _noAnswer(Uri url, Object error) =>
      _UrlAccessException(
        'Cannot read URL [${SecretNames.maskedUrl('$url')}]: '
        '${SecretNames.maskedUrlsIn('$error')}',
      );
}

final class _UrlAccessException implements Exception {
  const _UrlAccessException(this.message);

  final String message;

  @override
  String toString() => message;
}

@JS('fetch')
external JSPromise<_Response> _fetch(String url, _RequestInit init);

@JS('AbortSignal.timeout')
external JSObject _timeoutSignal(int milliseconds);

extension type _RequestInit._(JSObject _) implements JSObject {
  external factory _RequestInit({
    required String method,
    required String redirect,
    required JSObject headers,
  });
}

extension type _Response._(JSObject _) implements JSObject {
  external int get status;
  external _Headers get headers;
  external _Body? get body;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

extension type _Headers._(JSObject _) implements JSObject {
  external String? get(String name);
  external void forEach(JSFunction callback);
}

extension type _Body._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> cancel();
  external _Reader getReader();
}

extension type _Reader._(JSObject _) implements JSObject {
  external JSPromise<_Chunk> read();
  external JSPromise<JSAny?> cancel();
}

extension type _Chunk._(JSObject _) implements JSObject {
  external bool get done;
  external JSUint8Array? get value;
}
