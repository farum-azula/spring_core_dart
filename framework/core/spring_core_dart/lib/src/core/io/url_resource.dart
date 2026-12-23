import 'dart:typed_data';

import 'package:spring_core_dart/src/core/io/page_instead_of_file.dart';
import 'package:spring_core_dart/src/core/io/resource.dart';
import 'package:spring_core_dart/src/core/io/url_access_stub.dart'
    if (dart.library.io) 'package:spring_core_dart/src/core/io/url_access_io.dart'
    if (dart.library.js_interop) 'package:spring_core_dart/src/core/io/url_access_js.dart';
import 'package:spring_core_dart/src/core/io/url_fetcher.dart';

/// A [Resource] on a web server, read with an HTTP GET request.
///
/// `http:` and `https:` locations resolve to it, so configuration can be
/// imported from a config server (`spring.config.import=https://...`) and
/// `@PropertySource` can name a URL. Applications get it from a resource
/// loader; they rarely create one.
///
/// Reading is asynchronous only ([supportsSyncRead] is `false`), so such
/// imports need an asynchronous start (`runAsync`, Flutter). A status of
/// 400 or above fails the read. [exists] cannot ask the server
/// synchronously and is always `true`; [existsAsync] sends the `HEAD`
/// request Spring's `exists()` sends: only a 404, a 410 or no answer at
/// all means not found, and any other error status is left for the read
/// to report. `@PropertySource` (`ignoreResourceNotFound`) checks it
/// before reading; config data (`spring.config.import=https://...`) reads
/// the status with the same request and fails on an error status other
/// than 404 and 410, `optional:` or not. Both refuse an answer that is an
/// HTML page in the file's place ([readAsPropertyFile],
/// [PageInsteadOfFile]). It reads through a [UrlFetcher]: in a context,
/// the application's (the RestClient starter's, with the headers of the
/// HTTP service group whose base URL the address starts with); else the
/// platform's. On the Dart VM that reads with `dart:io`'s
/// `HttpClient`; on the web and the JavaScript platforms (node, Deno,
/// Supabase's Edge Runtime, Cloudflare Workers) with `fetch`, with the
/// same answers. A browser reads another origin only where its CORS allows
/// it.
///
/// ```dart
/// final resource = DefaultResourceLoader()
///     .getResource('https://example.com/config/app.properties');
/// final text = await resource.readAsString();
/// final sibling = resource.createRelative('app-dev.properties');
/// ```
///
/// Spring (Java):
/// ```java
/// Resource resource = new UrlResource("https://example.com/config/app.properties");
/// String text = resource.getContentAsString(StandardCharsets.UTF_8);
/// ```
class UrlResource extends AbstractResource {
  /// Creates the resource for [url]; nothing is requested yet. It is read
  /// through `fetcher` (the platform's client unless given). [configured]
  /// says that the address comes from the application's configuration or
  /// code, [allowInsecure] that `spring.remote.allow-insecure` allows a
  /// certificate that is not valid, [maxBytes] the most of it that is read
  /// (see [UrlRequest]), [sha256] the digest its content is pinned to.
  const UrlResource(
    this.url, {
    this._fetcher = const PlatformUrlFetcher(),
    this.configured = false,
    this.allowInsecure = false,
    this.maxBytes,
    this.sha256,
  });

  /// The URL that is requested.
  final Uri url;

  /// Whether the address comes from the application's configuration or
  /// code rather than from data it received.
  final bool configured;

  /// Whether a certificate that is not valid is accepted.
  final bool allowInsecure;

  /// The most bytes read of it (`spring.remote.max-size` for a location of
  /// the configuration); `null` or a negative number for no limit.
  final int? maxBytes;

  /// The SHA-256 its content is pinned to, in lowercase hexadecimal (the
  /// `sha256` of a location of the configuration), or `null`. A cache gives
  /// no kept copy with another one: the file at the address and its pin
  /// change together, in a new version of the application. Reading does not
  /// check it; `ResourceLocations` does.
  final String? sha256;

  final UrlFetcher _fetcher;

  /// The same resource marked as an address of the application's
  /// configuration or code; [allowInsecure] when insecure connections are
  /// allowed, [maxBytes] the most of it that is read, [sha256] the digest
  /// it is pinned to.
  UrlResource asConfigured({
    bool allowInsecure = false,
    int? maxBytes,
    String? sha256,
  }) => UrlResource(
    url,
    fetcher: _fetcher,
    configured: true,
    allowInsecure: allowInsecure,
    maxBytes: maxBytes,
    sha256: sha256,
  );

  /// Always `true`, because the server cannot be asked synchronously; use
  /// [existsAsync] to find out.
  @override
  bool exists() => true;

  /// Asks the server whether the resource is there: a `HEAD` request (a
  /// `GET` when the server rejects `HEAD`), like Spring's `exists()`. A
  /// 404, a 410 or no answer at all (a connection refused, a host that
  /// does not resolve) means it does not exist. Any other status means it
  /// does, an error status too (a 503, a 403): reading it then fails with
  /// that status, so an outage is never taken for a missing file.
  ///
  /// ```dart
  /// if (await resource.existsAsync()) {
  ///   final text = await resource.readAsString();
  /// }
  /// ```
  Future<bool> existsAsync() async {
    try {
      var answer = await _fetcher.fetch(_request('HEAD'));
      if (answer.status == 405 || answer.status == 501) {
        answer = await _fetcher.fetch(_request('GET'));
      }
      return answer.status != 404 && answer.status != 410;
    } on DataBufferLimitException {
      // Too large to read, so it is there.
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  String get description => 'URL [$url]';

  @override
  Uri get uri => url;

  @override
  String? get filename {
    final segments = url.pathSegments;
    return segments.isEmpty || segments.last.isEmpty ? null : segments.last;
  }

  @override
  Future<Uint8List> readAsBytes() async {
    final answer = await fetch();
    return answer.bytes;
  }

  /// The answer to a `GET` of the resource with [headers] (a cache's
  /// `If-None-Match` and `If-Modified-Since`): a 304 is returned as it is,
  /// a status of 300 or above fails with an exception naming the URL (its
  /// password masked) and the status (`HttpException` on the Dart VM); a
  /// redirect is one the fetcher did not follow. A body of more than
  /// [maxBytes] (the smaller of the argument and the resource's own) fails
  /// with a [DataBufferLimitException] as soon as that is known.
  Future<UrlAnswer> fetch({
    Map<String, String> headers = const {},
    int? maxBytes,
  }) async {
    final request = _request('GET', maxBytes: maxBytes).withHeaders(headers);
    final answer = await _fetcher.fetch(request);
    if (answer.status >= 300 && answer.status != 304) {
      throw UrlAccess.failure(url, answer.status);
    }
    // For a fetcher that does not know the limit.
    request.checkSize(answer.bytes.length);
    return answer;
  }

  /// Reads the resource as a property file (`.properties` or YAML): as
  /// [readAsBytes], and an answer whose `Content-Type` is an HTML page
  /// ([PageInsteadOfFile]: a sign-in portal, a proxy's block page, a
  /// static host's index page given for a misspelt file name) fails with
  /// an exception (`HttpException` on the Dart VM) naming the URL (its
  /// password masked), the status,
  /// the type and the size, never the page. `@PropertySource` and message
  /// bundles read a URL with it; an answer without a type, or with
  /// another (`text/plain`, `application/yaml`), is read as it is.
  ///
  /// ```dart
  /// final text = utf8.decode(await resource.readAsPropertyFile());
  /// ```
  Future<Uint8List> readAsPropertyFile() async {
    final answer = await fetch();
    final reason = PageInsteadOfFile.reason(
      status: answer.status,
      contentType: answer.header('content-type'),
      size: answer.bytes.length,
    );
    if (reason != null) {
      throw UrlAccess.notAPropertyFile(url, reason);
    }
    return answer.bytes;
  }

  /// Forgets the copy a cache keeps of the file, so that the next read asks
  /// the server. This one keeps none; the Flutter starter's, which it does,
  /// removes it.
  Future<void> evict() async {}

  /// The resource at [relativePath] resolved against this URL, such as a
  /// profile variant next to a config file. A leading `/` is ignored, as
  /// in Spring, so the path stays relative to this URL's directory.
  @override
  Resource createRelative(String relativePath) => UrlResource(
    url.resolve(
      relativePath.startsWith('/') ? relativePath.substring(1) : relativePath,
    ),
    fetcher: _fetcher,
    configured: configured,
    allowInsecure: allowInsecure,
    maxBytes: maxBytes,
  );

  UrlRequest _request(String method, {int? maxBytes}) => UrlRequest(
    url,
    method: method,
    configured: configured,
    allowInsecure: allowInsecure,
    maxBytes: _smaller(maxBytes, this.maxBytes),
  );

  // The smaller of two limits; one that is `null` or negative limits
  // nothing.
  static int? _smaller(int? a, int? b) => switch ((a, b)) {
    (final int a, final int b) when a >= 0 && b >= 0 => a < b ? a : b,
    (final int a, _) when a >= 0 => a,
    _ => b,
  };
}
