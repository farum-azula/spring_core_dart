import 'dart:collection';

import 'package:spring_web_dart/src/http_status.dart';
import 'package:spring_web_dart/src/problem_detail.dart';
import 'package:spring_web_dart/src/server/api_version_deprecation.dart';
import 'package:spring_web_dart/src/server/api_version_resolvers.dart';
import 'package:spring_web_dart/src/server/server_http_request.dart';
import 'package:spring_web_dart/src/server/server_http_response.dart';

/// Reads the text of an API version (`'1.2'`) into a value versions are
/// compared by.
///
/// The server parses the version of every request and the `version:` of
/// every mapping with the same parser, so the two compare. The default is
/// [SemanticApiVersionParser]; an application with versions of another
/// shape (dates, `v2024-10`) declares its own parser as a bean or sets it
/// with `ApiVersionConfigurer.setVersionParser`. A version the parser
/// cannot read (it throws) is an [InvalidApiVersionException], a 400.
///
/// ```dart
/// // Versions are dates: 2026-10-01.
/// @Component()
/// class DateVersionParser implements ApiVersionParser {
///   @override
///   DateTime parseVersion(String version) => DateTime.parse(version);
/// }
/// ```
///
/// Spring (Java): `org.springframework.web.accept.ApiVersionParser<V>`.
/// Here the interface has no type parameter, so a parser bean is found by
/// one type; an implementation returns its own `Comparable` (a
/// `DateTime`, a [SemanticApiVersion]).
abstract interface class ApiVersionParser {
  /// The value of [version]; throws when it is not a version.
  Comparable<Object?> parseVersion(String version);
}

/// Reads semantic versions: `1`, `1.2`, `1.2.3`, where a missing minor or
/// patch number is `0`. Text before the first digit is skipped, so `v1.2`
/// is `1.2.0`. Anything else is a [FormatException].
///
/// ```dart
/// const parser = SemanticApiVersionParser();
/// parser.parseVersion('v1.2'); // 1.2.0
/// parser.parseVersion('1.2') == parser.parseVersion('1.2.0'); // true
/// ```
///
/// Spring (Java): `SemanticApiVersionParser`.
final class SemanticApiVersionParser implements ApiVersionParser {
  /// The parser; it keeps no state.
  const SemanticApiVersionParser();

  static final _pattern = RegExp(r'^(\d+)(?:\.(\d+))?(?:\.(\d+))?$');

  @override
  SemanticApiVersion parseVersion(String version) {
    final digits = version.indexOf(_digit);
    final match = digits < 0
        ? null
        : _pattern.firstMatch(version.substring(digits));
    if (match == null) {
      throw FormatException('Invalid API version format', version);
    }
    return SemanticApiVersion(
      int.parse(match[1]!),
      int.parse(match[2] ?? '0'),
      int.parse(match[3] ?? '0'),
    );
  }

  static final _digit = RegExp('[0-9]');
}

/// A semantic version: [major], [minor] and [patch] numbers, compared in
/// that order. Its text is always the three numbers (`1.2.0`).
///
/// Spring (Java): `SemanticApiVersionParser.Version`.
final class SemanticApiVersion implements Comparable<SemanticApiVersion> {
  /// The version [major].[minor].[patch].
  const SemanticApiVersion(this.major, this.minor, this.patch);

  /// The major number.
  final int major;

  /// The minor number; `0` when the text had none.
  final int minor;

  /// The patch number; `0` when the text had none.
  final int patch;

  @override
  int compareTo(SemanticApiVersion other) {
    final byMajor = major.compareTo(other.major);
    if (byMajor != 0) {
      return byMajor;
    }
    final byMinor = minor.compareTo(other.minor);
    return byMinor != 0 ? byMinor : patch.compareTo(other.patch);
  }

  @override
  bool operator ==(Object other) =>
      other is SemanticApiVersion &&
      major == other.major &&
      minor == other.minor &&
      patch == other.patch;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// What a server does with the API version of its requests: where it is
/// read from, how it is parsed, which versions are supported, whether one
/// is required, and what a deprecated version adds to the answer.
///
/// The web starter makes one ([DefaultApiVersionStrategy]) from
/// `spring.mvc.apiversion.*` and `WebMvcConfigurer.configureApiVersioning`;
/// the controllers' router asks it for the version of each request and
/// chooses the mapping by it. Applications configure it and rarely call
/// it.
///
/// Spring (Java): `org.springframework.web.accept.ApiVersionStrategy`.
abstract class ApiVersionStrategy {
  /// A strategy for a subclass.
  const ApiVersionStrategy();

  /// The text of the version [request] carries (a header, a query
  /// parameter, ...), or `null` when it has none.
  String? resolveVersion(ServerHttpRequest request);

  /// The value of [version], as the configured parser reads it.
  Comparable<Object?> parseVersion(String version);

  /// Checks [requestVersion] (`null`: the request has none): a
  /// [MissingApiVersionException] when a version is required and there is
  /// none, an [InvalidApiVersionException] when the version is not
  /// supported.
  void validateVersion(
    Comparable<Object?>? requestVersion,
    ServerHttpRequest request,
  );

  /// The version of a request that has none; `null` when there is no
  /// default.
  Comparable<Object?>? get defaultVersion;

  /// The version of [request], parsed and validated, or the
  /// [defaultVersion] when it has none; `null` when it has none and there
  /// is no default (and none is required). A version that does not parse
  /// is an [InvalidApiVersionException].
  Comparable<Object?>? resolveParseAndValidateVersion(
    ServerHttpRequest request,
  ) {
    final value = resolveVersion(request);
    Comparable<Object?>? version;
    if (value == null) {
      version = defaultVersion;
    } else {
      try {
        version = parseVersion(value);
      } on Object catch (error) {
        throw InvalidApiVersionException(value, null, error);
      }
    }
    validateVersion(version, request);
    return version;
  }

  /// Lets the deprecation handler tell the client that [version] is
  /// deprecated (headers of [response]) when it is; [handler] is the
  /// handler chosen for [request]. Called before the handler runs.
  void handleDeprecations(
    Comparable<Object?> version,
    Object handler,
    ServerHttpRequest request,
    ServerHttpResponse response,
  );
}

/// The [ApiVersionStrategy] made of version resolvers, a parser, the
/// supported versions and a deprecation handler.
///
/// The first of [versionResolvers] that finds a version wins. A version is
/// required unless there is a [defaultVersion] (or `versionRequired` is
/// `false`); both at once is an `ArgumentError`. A request version must be
/// supported: one of [addSupportedVersion]'s, the default version, or,
/// while [detectSupportedVersions] is on, one of the `version:`s of the
/// mappings ([addMappedVersion]); a `supportedVersionPredicate` replaces
/// that check.
///
/// ```dart
/// final strategy = DefaultApiVersionStrategy(
///   [HeaderApiVersionResolver('API-Version')],
///   const SemanticApiVersionParser(),
///   defaultVersion: '1.0',
/// )..addSupportedVersion('1.1');
/// ```
///
/// Spring (Java): `DefaultApiVersionStrategy`.
final class DefaultApiVersionStrategy extends ApiVersionStrategy {
  /// A strategy reading the version with [versionResolvers] (at least
  /// one) and [versionParser].
  DefaultApiVersionStrategy(
    List<ApiVersionResolver> versionResolvers,
    ApiVersionParser versionParser, {
    bool? versionRequired,
    String? defaultVersion,
    this.detectSupportedVersions = true,
    this.supportedVersionPredicate,
    this.deprecationHandler,
  }) : versionResolvers = List.unmodifiable(versionResolvers),
       _parser = versionParser,
       versionRequired = versionRequired ?? defaultVersion == null,
       defaultVersion = defaultVersion == null
           ? null
           : versionParser.parseVersion(defaultVersion) {
    if (versionResolvers.isEmpty) {
      throw ArgumentError.value(
        versionResolvers,
        'versionResolvers',
        'At least one ApiVersionResolver is required',
      );
    }
    if (defaultVersion != null && (versionRequired ?? false)) {
      throw ArgumentError(
        'versionRequired cannot be set to true if a defaultVersion is also '
        'configured',
      );
    }
    if (this.defaultVersion case final version?) {
      _supported.add(version);
    }
  }

  /// The resolvers, asked in order; the first version found wins.
  final List<ApiVersionResolver> versionResolvers;

  final ApiVersionParser _parser;

  /// Whether a request without a version (and no default) is a
  /// [MissingApiVersionException].
  final bool versionRequired;

  @override
  final Comparable<Object?>? defaultVersion;

  /// Whether the `version:`s of the mappings count as supported versions
  /// ([addMappedVersion]); `false`: only those added with
  /// [addSupportedVersion].
  final bool detectSupportedVersions;

  /// Tells clients about deprecated versions; `null`: nothing is added.
  final ApiVersionDeprecationHandler? deprecationHandler;

  /// Decides which request versions are supported, in place of the
  /// supported and mapped versions; `null`: those decide.
  final bool Function(Comparable<Object?> version)? supportedVersionPredicate;

  final _supported = SplayTreeSet<Comparable<Object?>>(_compare);
  final _mapped = SplayTreeSet<Comparable<Object?>>(_compare);

  static int _compare(Comparable<Object?> a, Comparable<Object?> b) =>
      a.compareTo(b);

  /// Adds [version] to the supported versions.
  void addSupportedVersion(String version) =>
      _supported.add(parseVersion(version));

  /// Adds the [version] of a mapping; a supported version while
  /// [detectSupportedVersions] is on. The router calls it at startup.
  void addMappedVersion(String version) => _mapped.add(parseVersion(version));

  /// The supported versions, in order (without the mappings' ones).
  Iterable<Comparable<Object?>> get supportedVersions => _supported;

  /// The versions of the mappings, in order.
  Iterable<Comparable<Object?>> get mappedVersions => _mapped;

  @override
  String? resolveVersion(ServerHttpRequest request) {
    for (final resolver in versionResolvers) {
      if (resolver.resolveVersion(request) case final version?) {
        return version;
      }
    }
    return null;
  }

  @override
  Comparable<Object?> parseVersion(String version) =>
      _parser.parseVersion(version);

  @override
  void validateVersion(
    Comparable<Object?>? requestVersion,
    ServerHttpRequest request,
  ) {
    if (requestVersion == null) {
      if (versionRequired) {
        throw MissingApiVersionException();
      }
      return;
    }
    final supported = switch (supportedVersionPredicate) {
      final predicate? => predicate(requestVersion),
      null =>
        _supported.contains(requestVersion) ||
            (detectSupportedVersions && _mapped.contains(requestVersion)),
    };
    if (!supported) {
      throw InvalidApiVersionException('$requestVersion');
    }
  }

  @override
  void handleDeprecations(
    Comparable<Object?> version,
    Object handler,
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) => deprecationHandler?.handleVersion(version, handler, request, response);

  @override
  String toString() =>
      'DefaultApiVersionStrategy[supportedVersions=${_supported.toList()}, '
      'mappedVersions=${_mapped.toList()}, '
      'detectSupportedVersions=$detectSupportedVersions, '
      'versionRequired=$versionRequired, defaultVersion=$defaultVersion]';
}

/// The error of a request whose API version does not parse or is not
/// supported, answered with a 400 problem: `Invalid API version: '1.7.0'.`
///
/// Spring (Java): `org.springframework.web.accept.InvalidApiVersionException`.
class InvalidApiVersionException extends ResponseStatusException {
  /// [version] is invalid; [message] replaces the default detail, [cause]
  /// is the parser's error.
  InvalidApiVersionException(this.version, [String? message, Object? cause])
    : super(
        HttpStatus.badRequest,
        message ?? "Invalid API version: '$version'.",
        cause,
      );

  /// The version the request asked for.
  final String version;
}

/// The error of a request without an API version where one is required,
/// answered with a 400 problem: `API version is required.`
///
/// Spring (Java): `MissingApiVersionException`.
class MissingApiVersionException extends ResponseStatusException {
  /// The error; its detail is fixed.
  MissingApiVersionException()
    : super(HttpStatus.badRequest, 'API version is required.');
}

/// The error of a request whose API version is supported but matches no
/// mapping of the endpoint: the highest mapping at or below it has a
/// fixed version (`'1.5'`, not `'1.5+'`) that is not the request's. A
/// 400 problem, as an [InvalidApiVersionException].
///
/// Spring (Java): `NotAcceptableApiVersionException`.
class NotAcceptableApiVersionException extends InvalidApiVersionException {
  /// [version] matches no mapping.
  NotAcceptableApiVersionException(super.version);
}
