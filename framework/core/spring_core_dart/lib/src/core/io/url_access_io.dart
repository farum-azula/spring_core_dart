import 'dart:io';
import 'dart:typed_data';

import 'package:spring_core_dart/src/core/io/page_instead_of_file.dart';
import 'package:spring_core_dart/src/core/io/url_fetcher.dart';
import 'package:spring_core_dart/src/core/io/url_redirects.dart';
import 'package:spring_core_dart/src/core/secret_names.dart';

/// The network access of `UrlResource` and of the config data loader,
/// through `dart:io`'s `HttpClient`.
///
/// Internal: a conditional import picks this file where `dart:io` is, the
/// `fetch` variant on the web and the JavaScript platforms, so neither
/// `UrlResource` nor the config data loader imports either. Spring has no
/// equivalent; it opens a `java.net.URLConnection` directly.
abstract final class UrlAccess {
  /// The answer to [request], whatever its status: the body read for a
  /// `GET` below 300, left unread otherwise (the connection is closed),
  /// redirects followed as [UrlRedirects] says. Throws the [IOException]
  /// of a server that gives no answer, or none within [timeout], naming
  /// the URL with its password and secret query parameters masked.
  static Future<UrlAnswer> exchange(
    UrlRequest request, {
    required Duration timeout,
  }) async {
    final client = HttpClient()..connectionTimeout = _connectTimeout;
    if (request.allowInsecure) {
      client.badCertificateCallback = (_, _, _) => true;
    }
    final shown = SecretNames.maskedUrl('${request.url}');
    try {
      final answer = await _exchange(client, request).timeout(
        timeout,
        onTimeout: () => throw HttpException('no answer within $timeout'),
      );
      return answer;
    } on HttpException catch (error) {
      // Its own text would end with the URL, secrets and all.
      throw HttpException('Cannot read URL [$shown]: ${error.message}');
    } finally {
      client.close(force: true);
    }
  }

  static const _connectTimeout = Duration(seconds: 10);

  static Future<UrlAnswer> _exchange(
    HttpClient client,
    UrlRequest request,
  ) async {
    var url = request.url;
    var sent = request.headers;
    for (var count = 1; ; count++) {
      final outgoing = await client.openUrl(request.method, url);
      outgoing.followRedirects = false;
      sent.forEach(outgoing.headers.set);
      final response = await outgoing.close();
      final headers = <String, String>{};
      response.headers.forEach(
        (name, values) => headers[name] = values.join(', '),
      );
      final status = response.statusCode;
      final next = UrlRedirects.next(
        url,
        status,
        headers['location'],
        count: count,
        allowInsecure: request.allowInsecure,
      );
      if (next != null) {
        // Not read: a body that stalls would hold the read up.
        response.listen(null).cancel().ignore();
        sent = UrlRedirects.headers(url, next, sent);
        url = next;
        continue;
      }
      if (request.method != 'GET' || status >= 300) {
        return UrlAnswer(status: status, headers: headers);
      }
      final plain =
          response.compressionState ==
          HttpClientResponseCompressionState.notCompressed;
      final length = response.contentLength;
      final bytes = await request.readBody(
        response,
        contentLength: plain && length >= 0 ? length : null,
      );
      return UrlAnswer(status: status, headers: headers, bytes: bytes);
    }
  }

  /// The failure of a read of [url] that the server answered with
  /// [status]: an [HttpException] naming the URL, its password masked.
  static Exception failure(Uri url, int status) {
    final shown = SecretNames.maskedUrl('$url');
    final why = UrlRedirects.notFollowed(status);
    return HttpException(
      'Cannot read URL [$shown]: HTTP $status$why',
      uri: Uri.parse(shown),
    );
  }

  /// The failure of [url] read as a property file for [reason]
  /// ([PageInsteadOfFile]).
  static Exception notAPropertyFile(Uri url, String reason) => HttpException(
    'Cannot read URL [${SecretNames.maskedUrl('$url')}] as a property '
    'file: $reason',
  );

  /// The body of a GET request to [url]. A status of 400 or above throws
  /// an [HttpException]; network errors propagate.
  static Future<Uint8List> readUrl(Uri url) async {
    final answer = await getUrl(url);
    return answer.bytes;
  }

  /// The answer to a GET request to [url]: its status, its `Content-Type`
  /// (`null` when it has none) and its body. A status of 400 or above
  /// throws an [HttpException] naming the URL, its password and secret
  /// query parameters masked ([SecretNames.maskedUrl]), and the status,
  /// the body drained, never read; network errors propagate.
  static Future<({int status, String? contentType, Uint8List bytes})> getUrl(
    Uri url,
  ) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(url);
      final response = await request.close();
      if (response.statusCode >= 400) {
        await response.drain<void>();
        final shown = SecretNames.maskedUrl('$url');
        throw HttpException(
          'Cannot read URL [$shown]: HTTP ${response.statusCode}',
          uri: Uri.parse(shown),
        );
      }
      final builder = BytesBuilder(copy: false);
      await response.forEach(builder.add);
      return (
        status: response.statusCode,
        contentType: response.headers.value(HttpHeaders.contentTypeHeader),
        bytes: builder.takeBytes(),
      );
    } finally {
      client.close();
    }
  }

  /// The body of [url] read as a property file (`.properties` or YAML):
  /// as [readUrl], and an answer that is an HTML page
  /// ([PageInsteadOfFile]) throws an [HttpException] naming the URL, its
  /// password masked, the status, the `Content-Type` and the size, never
  /// the body.
  static Future<Uint8List> readPropertyFileUrl(Uri url) async {
    final answer = await getUrl(url);
    final reason = PageInsteadOfFile.reason(
      status: answer.status,
      contentType: answer.contentType,
      size: answer.bytes.length,
    );
    if (reason != null) {
      throw HttpException(
        'Cannot read URL [${SecretNames.maskedUrl('$url')}] as a property '
        'file: $reason',
      );
    }
    return answer.bytes;
  }

  /// The status [url] answers: a `HEAD` request, repeated as a `GET` when
  /// the server rejects `HEAD` with 405 or 501, redirects followed. The
  /// body of the answer is drained, never read.
  ///
  /// Throws the [IOException] of a server that gives no answer: a
  /// connection refused or reset, a host that does not resolve, a TLS
  /// failure, a redirect loop.
  static Future<int> urlStatus(Uri url) async {
    final client = HttpClient();
    try {
      final head = await client.headUrl(url);
      var response = await head.close();
      await response.drain<void>();
      if (response.statusCode == HttpStatus.methodNotAllowed ||
          response.statusCode == HttpStatus.notImplemented) {
        final get = await client.getUrl(url);
        response = await get.close();
        await response.drain<void>();
      }
      return response.statusCode;
    } finally {
      client.close();
    }
  }

  /// Whether [url] is there to be read: `false` when it answers 404 or 410
  /// (the two statuses Java's `HttpURLConnection` reads as a missing file)
  /// or gives no answer at all ([urlStatus] throws); `true` for any other
  /// status, an error status included, so that the read then fails with
  /// that status instead of the resource being taken for missing.
  ///
  /// Spring's `AbstractFileResolvingResource.exists()` also takes a 404
  /// and no answer for missing, but another error status only when its
  /// answer has no body (with a body it exists, and the read fails); here
  /// the body never decides.
  static Future<bool> urlExists(Uri url) async {
    try {
      final status = await urlStatus(url);
      return status != HttpStatus.notFound && status != HttpStatus.gone;
    } on IOException {
      return false;
    }
  }
}
