import 'dart:typed_data';

import 'package:spring_core_dart/src/core/io/url_access_stub.dart'
    if (dart.library.io) 'package:spring_core_dart/src/core/io/url_access_io.dart'
    if (dart.library.js_interop) 'package:spring_core_dart/src/core/io/url_access_js.dart';

/// How a `UrlResource` asks a server for its content: the one place every
/// `http:` and `https:` location is read through, whoever reads it (a
/// theme, a WebAssembly module, `@Value`, a cache).
///
/// The application context uses the application's `UrlFetcher` bean when
/// it has one, else [PlatformUrlFetcher]. The RestClient starter declares
/// one, so that a location is read with the client of the HTTP service
/// group whose base URL it starts with (its headers, timeouts and
/// interceptors) and through the starter's allowed addresses. A fetcher
/// answers every status; it throws only when the server gives no answer
/// or the request is refused before it is sent.
///
/// ```dart
/// // Every location of the company's CDN read with its key.
/// final class CdnFetcher implements UrlFetcher {
///   const CdnFetcher(this.key);
///
///   final String key;
///
///   @override
///   Future<UrlAnswer> fetch(UrlRequest request) =>
///       const PlatformUrlFetcher().fetch(
///         request.url.host == 'cdn.example.com'
///             ? request.withHeaders({'X-Api-Key': key})
///             : request,
///       );
/// }
/// ```
///
/// Spring (Java): no counterpart; `UrlResource` opens a
/// `java.net.URLConnection` itself.
abstract interface class UrlFetcher {
  /// The answer of the server to [request].
  Future<UrlAnswer> fetch(UrlRequest request);
}

/// A request a [UrlFetcher] sends: a `GET` or a `HEAD` of [url].
final class UrlRequest {
  /// A request of [url] by [method], with [headers].
  const UrlRequest(
    this.url, {
    this.method = 'GET',
    this.headers = const {},
    this.configured = false,
    this.allowInsecure = false,
  });

  /// The address asked.
  final Uri url;

  /// `GET` or `HEAD`.
  final String method;

  /// Headers of the request (a cache's `If-None-Match`).
  final Map<String, String> headers;

  /// Whether the address comes from the application's configuration or
  /// code (a location of its properties, `@Value`) rather than from data
  /// it received: an allow list of outgoing addresses lets such an
  /// address through, as it does the base URL of a group.
  final bool configured;

  /// Whether `spring.remote.allow-insecure` allows a certificate that is
  /// expired, self-signed or for another host.
  final bool allowInsecure;

  /// The same request with [more] headers added.
  UrlRequest withHeaders(Map<String, String> more) => UrlRequest(
    url,
    method: method,
    headers: {...headers, ...more},
    configured: configured,
    allowInsecure: allowInsecure,
  );
}

/// The answer of a server to a [UrlRequest]: its [status], its [headers]
/// and its body ([bytes], empty for a `HEAD`, a 304 and an error status).
final class UrlAnswer {
  /// An answer with [status], [headers] and [bytes].
  UrlAnswer({
    required this.status,
    Map<String, String> headers = const {},
    Uint8List? bytes,
  }) : headers = {
         for (final MapEntry(:key, :value) in headers.entries)
           key.toLowerCase(): value,
       },
       bytes = bytes ?? Uint8List(0);

  /// The HTTP status.
  final int status;

  /// The headers, by lowercase name.
  final Map<String, String> headers;

  /// The body.
  final Uint8List bytes;

  /// The value of the header [name], whatever its case.
  String? header(String name) => headers[name.toLowerCase()];
}

/// The platform's own HTTP client: `dart:io`'s `HttpClient` on the Dart
/// VM and Flutter's native platforms, `fetch` on the web and the
/// JavaScript platforms. The credentials of a URL
/// (`https://user:password@host/...`) are sent as Basic authentication.
///
/// It follows at most five redirects, only to `http` or `https`, never
/// from `https` to `http` unless the request allows insecure connections,
/// and sends the request's headers on to the same origin only; a redirect
/// it does not follow is the answer. A browser follows redirects itself.
/// An exchange that takes longer than [timeout] fails; a connection is
/// waited for at most ten seconds on the Dart VM.
final class PlatformUrlFetcher implements UrlFetcher {
  /// The platform's client, giving up after [timeout].
  const PlatformUrlFetcher({this.timeout = const Duration(seconds: 60)});

  /// The longest a whole exchange may take, the body included.
  final Duration timeout;

  @override
  Future<UrlAnswer> fetch(UrlRequest request) =>
      UrlAccess.exchange(request, timeout: timeout);
}
