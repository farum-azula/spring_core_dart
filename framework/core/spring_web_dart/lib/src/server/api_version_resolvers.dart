import 'package:spring_web_dart/src/http_headers.dart';
import 'package:spring_web_dart/src/media_type.dart';
import 'package:spring_web_dart/src/server/api_version_strategy.dart';
import 'package:spring_web_dart/src/server/server_http_request.dart';

/// Finds the text of the API version a request asks for: in a header, a
/// query parameter, a path segment or a parameter of a media type.
///
/// An `ApiVersionStrategy` asks its resolvers in order; the first that
/// finds a version wins. The four built-in ones are set by
/// `spring.mvc.apiversion.use.*` or `ApiVersionConfigurer`; an
/// application adds its own as a bean or with
/// `ApiVersionConfigurer.useVersionResolver`, after the built-in ones.
///
/// ```dart
/// // The version is the subdomain: v2.api.example.
/// @Component()
/// class HostVersionResolver implements ApiVersionResolver {
///   @override
///   String? resolveVersion(ServerHttpRequest request) =>
///       RegExp(r'^v(\d+)\.').firstMatch(request.uri.host)?.group(1);
/// }
///
/// ApiVersionResolver.of((request) => request.headers['X-Version']);
/// ```
///
/// Spring (Java): `org.springframework.web.accept.ApiVersionResolver`.
abstract interface class ApiVersionResolver {
  /// A resolver that calls [resolve].
  factory ApiVersionResolver.of(
    String? Function(ServerHttpRequest request) resolve,
  ) = _FunctionApiVersionResolver;

  /// The version text of [request], or `null` when this resolver finds
  /// none.
  String? resolveVersion(ServerHttpRequest request);
}

final class _FunctionApiVersionResolver implements ApiVersionResolver {
  _FunctionApiVersionResolver(this._resolve);

  final String? Function(ServerHttpRequest request) _resolve;

  @override
  String? resolveVersion(ServerHttpRequest request) => _resolve(request);
}

/// The version in the request header [headerName] (its first value), such
/// as `API-Version: 1.2`.
///
/// Spring (Java): `HeaderApiVersionResolver`.
final class HeaderApiVersionResolver implements ApiVersionResolver {
  /// A resolver reading [headerName].
  const HeaderApiVersionResolver(this.headerName);

  /// The header that holds the version.
  final String headerName;

  @override
  String? resolveVersion(ServerHttpRequest request) =>
      request.headers[headerName];
}

/// The version in the query parameter [queryParamName] (its first value),
/// such as `?version=1.2`.
///
/// Spring (Java): `QueryApiVersionResolver`.
final class QueryApiVersionResolver implements ApiVersionResolver {
  /// A resolver reading [queryParamName].
  const QueryApiVersionResolver(this.queryParamName);

  /// The query parameter that holds the version.
  final String queryParamName;

  @override
  String? resolveVersion(ServerHttpRequest request) =>
      request.queryParameters[queryParamName]?.firstOrNull;
}

/// The version in the path segment [pathSegmentIndex] (from 0) of the
/// path inside the context path: with `0`, `/1.2/books` asks for `1.2`.
///
/// Without [versionedPath] every path is versioned: a path with fewer
/// segments is an [InvalidApiVersionException], so this resolver never
/// gives way to the next one. With it, a path it refuses (`/health`) has
/// no version.
///
/// ```dart
/// // /api/1.2/books is versioned, /health is not.
/// PathApiVersionResolver(1, (path) => path.startsWith('/api/'));
/// ```
///
/// Spring (Java): `PathApiVersionResolver`, whose predicate takes a
/// `RequestPath`.
final class PathApiVersionResolver implements ApiVersionResolver {
  /// A resolver reading the segment [pathSegmentIndex] of every path, or
  /// of the paths [versionedPath] accepts.
  PathApiVersionResolver(this.pathSegmentIndex, [this.versionedPath]) {
    if (pathSegmentIndex < 0) {
      throw ArgumentError.value(
        pathSegmentIndex,
        'pathSegmentIndex',
        "'pathSegmentIndex' must be >= 0",
      );
    }
  }

  /// The index of the segment that holds the version.
  final int pathSegmentIndex;

  /// Which paths (inside the context path) are versioned; `null`: all.
  final bool Function(String path)? versionedPath;

  @override
  String? resolveVersion(ServerHttpRequest request) {
    final path = request.path;
    if (versionedPath case final versioned? when !versioned(path)) {
      return null;
    }
    final segments = (path.startsWith('/') ? path.substring(1) : path).split(
      '/',
    );
    if (pathSegmentIndex < segments.length &&
        (segments.length > 1 || segments.single.isNotEmpty)) {
      return segments[pathSegmentIndex];
    }
    throw InvalidApiVersionException(
      'No path segment at index $pathSegmentIndex',
    );
  }
}

/// The version in the parameter [parameterName] of a media type
/// compatible with [compatibleMediaType]: first in the `Accept` header
/// (`Accept: application/vnd.books+json;v=1.2`), then in the
/// `Content-Type`. A header value that is not a valid media type gives no
/// version here (the server answers an invalid `Accept` with a 406 when
/// it chooses by it, an invalid `Content-Type` of a body with a 415).
///
/// Spring (Java): `MediaTypeParamApiVersionResolver`.
final class MediaTypeParamApiVersionResolver implements ApiVersionResolver {
  /// A resolver reading [parameterName] of the media types compatible with
  /// [compatibleMediaType].
  const MediaTypeParamApiVersionResolver(
    this.compatibleMediaType,
    this.parameterName,
  );

  /// The media type whose parameter is read, matched with
  /// `MediaType.isCompatibleWith`.
  final MediaType compatibleMediaType;

  /// The name of the parameter that holds the version.
  final String parameterName;

  @override
  String? resolveVersion(ServerHttpRequest request) {
    for (final header in request.headers.getAll(HttpHeaders.acceptHeader)) {
      for (final type in _parse(header)) {
        if (compatibleMediaType.isCompatibleWith(type)) {
          if (type.getParameter(parameterName) case final version?) {
            return version;
          }
        }
      }
    }
    for (final type in _parse(request.headers.contentType)) {
      if (compatibleMediaType.isCompatibleWith(type)) {
        return type.getParameter(parameterName);
      }
    }
    return null;
  }

  static List<MediaType> _parse(String? header) {
    try {
      return MediaType.parseMediaTypes(header);
    } on InvalidMediaTypeException {
      return const [];
    }
  }
}
