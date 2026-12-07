import 'package:spring_web_dart/src/http_headers.dart';
import 'package:spring_web_dart/src/media_type.dart';
import 'package:spring_web_dart/src/server/api_version_strategy.dart';
import 'package:spring_web_dart/src/server/server_http_request.dart';
import 'package:spring_web_dart/src/server/server_http_response.dart';

/// Tells the clients of a deprecated API version so, in the headers of
/// the answers to their requests.
///
/// The server calls it for every request with a version, after choosing
/// the handler and before calling it. The built-in one is
/// [StandardApiVersionDeprecationHandler]; declare one as a bean or set it
/// with `ApiVersionConfigurer.setDeprecationHandler`.
///
/// Spring (Java):
/// `org.springframework.web.accept.ApiVersionDeprecationHandler`.
abstract interface class ApiVersionDeprecationHandler {
  /// Adds what tells the client that [version] is deprecated to
  /// [response], when it is; [handler] is the handler chosen for
  /// [request].
  void handleVersion(
    Comparable<Object?> version,
    Object handler,
    ServerHttpRequest request,
    ServerHttpResponse response,
  );
}

/// Tells clients of deprecated versions with the headers of RFC 9745
/// (`Deprecation: @1767225600`, the date in seconds) and RFC 8594
/// (`Sunset: Thu, 01 Jul 2027 00:00:00 GMT`, an HTTP date), and `Link`
/// headers to pages about either (`<https://...>; rel="deprecation";
/// type="text/html"`).
///
/// Each deprecated version is configured with [configureVersion]; a
/// request for another version gets nothing.
///
/// ```dart
/// @Configuration()
/// class VersionConfig {
///   @Bean()
///   ApiVersionDeprecationHandler deprecations() =>
///       StandardApiVersionDeprecationHandler()
///         ..configureVersion('1.0')
///             .setDeprecationDate(DateTime.utc(2026, 1, 1))
///             .setDeprecationLink(Uri.parse('https://api.example/v1'))
///             .setSunsetDate(DateTime.utc(2027, 7, 1));
/// }
/// ```
///
/// Spring (Java): `StandardApiVersionDeprecationHandler`.
final class StandardApiVersionDeprecationHandler
    implements ApiVersionDeprecationHandler {
  /// A handler reading the configured versions with [parser], which must
  /// be the parser of the requests' versions
  /// ([SemanticApiVersionParser] by default).
  StandardApiVersionDeprecationHandler([
    this.parser = const SemanticApiVersionParser(),
  ]);

  /// Reads the versions given to [configureVersion].
  final ApiVersionParser parser;

  final _versions = <DeprecatedApiVersionSpec>[];

  /// Marks [version] as deprecated; the returned spec says what its
  /// clients are told.
  DeprecatedApiVersionSpec configureVersion(String version) {
    final parsed = parser.parseVersion(version);
    _versions.removeWhere((spec) => spec.version.compareTo(parsed) == 0);
    final spec = DeprecatedApiVersionSpec._(parsed);
    _versions.add(spec);
    return spec;
  }

  @override
  void handleVersion(
    Comparable<Object?> version,
    Object handler,
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) {
    for (final spec in _versions) {
      if (spec.version.compareTo(version) != 0 ||
          !spec._requestPredicate(request)) {
        continue;
      }
      final headers = response.headers;
      if (spec._deprecationDate case final date?) {
        headers.set(_deprecationHeader, date);
      }
      if (spec._deprecationLink case final link?) {
        headers.add(HttpHeaders.linkHeader, link);
      }
      if (spec._sunsetDate case final date?) {
        headers.set(_sunsetHeader, date);
      }
      if (spec._sunsetLink case final link?) {
        headers.add(HttpHeaders.linkHeader, link);
      }
    }
  }

  static const _deprecationHeader = 'Deprecation';
  static const _sunsetHeader = 'Sunset';

  @override
  String toString() => 'StandardApiVersionDeprecationHandler $_versions';
}

/// What the clients of one deprecated version are told, set with chained
/// calls on what [StandardApiVersionDeprecationHandler.configureVersion]
/// returns.
///
/// Spring (Java): `StandardApiVersionDeprecationHandler.VersionSpec`.
final class DeprecatedApiVersionSpec {
  DeprecatedApiVersionSpec._(this.version);

  /// The deprecated version.
  final Comparable<Object?> version;

  bool Function(ServerHttpRequest request) _requestPredicate = _all;
  String? _deprecationDate;
  String? _deprecationLink;
  String? _sunsetDate;
  String? _sunsetLink;

  static bool _all(ServerHttpRequest request) => true;

  /// Tells only the requests [predicate] accepts; all by default.
  DeprecatedApiVersionSpec setRequestPredicate(
    bool Function(ServerHttpRequest request) predicate,
  ) {
    _requestPredicate = predicate;
    return this;
  }

  /// The `Deprecation` header: [date] in seconds (`@1767225600`).
  DeprecatedApiVersionSpec setDeprecationDate(DateTime date) {
    _deprecationDate = '@${date.millisecondsSinceEpoch ~/ 1000}';
    return this;
  }

  /// A `Link` header to [uri] with `rel="deprecation"` and the
  /// [mediaType] of the page (`text/html` by default).
  DeprecatedApiVersionSpec setDeprecationLink(
    Uri uri, [
    String mediaType = MediaType.textHtml,
  ]) {
    _deprecationLink = _link(uri, 'deprecation', mediaType);
    return this;
  }

  /// The `Sunset` header: [date] as an HTTP date.
  DeprecatedApiVersionSpec setSunsetDate(DateTime date) {
    _sunsetDate = HttpHeaders.formatDate(date);
    return this;
  }

  /// A `Link` header to [uri] with `rel="sunset"` and the [mediaType] of
  /// the page (`text/html` by default).
  DeprecatedApiVersionSpec setSunsetLink(
    Uri uri, [
    String mediaType = MediaType.textHtml,
  ]) {
    _sunsetLink = _link(uri, 'sunset', mediaType);
    return this;
  }

  // A header value from the application's own configuration; a CR, LF or
  // `>` in the URI would break the header, so it is refused at once.
  static String _link(Uri uri, String rel, String mediaType) {
    final text = '$uri';
    if (text.contains(RegExp('[\r\n>]')) || mediaType.contains(_unsafe)) {
      throw ArgumentError.value(text, 'uri', 'not usable in a Link header');
    }
    return '<$text>; rel="$rel"; type="$mediaType"';
  }

  static final _unsafe = RegExp('[\r\n"]');

  @override
  String toString() =>
      'DeprecatedApiVersionSpec[$version, deprecation=$_deprecationDate, '
      'sunset=$_sunsetDate]';
}
