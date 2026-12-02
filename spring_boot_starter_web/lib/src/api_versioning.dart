import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_web/src/config/web_properties.dart';
import 'package:spring_boot_starter_web/src/handler_method.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// Sets how the server reads and checks the API version of its requests;
/// a `WebMvcConfigurer` gets it in `configureApiVersioning`.
///
/// Versioning is on once a resolver is added (`useRequestHeader`,
/// `useQueryParam`, `useMediaTypeParameter`, `usePathSegment` or
/// `useVersionResolver`); the other settings without a resolver stop the
/// start. The starter applies `spring.mvc.apiversion.*` first, then the
/// `ApiVersionResolver`, `ApiVersionParser` and
/// `ApiVersionDeprecationHandler` beans, then every `WebMvcConfigurer` in
/// bean order, as Spring Boot's own configurer comes first. It needs
/// `spring.mvc.apiversion.enabled: true`, which puts the version routing
/// in the build.
///
/// ```dart
/// @Configuration()
/// class VersionConfig with WebMvcConfigurer {
///   @override
///   void configureApiVersioning(ApiVersionConfigurer configurer) =>
///       configurer
///           .useRequestHeader('API-Version')
///           .addSupportedVersions(['1.0', '1.1', '2.0'])
///           .setDefaultVersion('1.0');
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// @Configuration
/// class VersionConfig implements WebMvcConfigurer {
///   @Override
///   public void configureApiVersioning(ApiVersionConfigurer configurer) {
///     configurer.useRequestHeader("API-Version")
///         .addSupportedVersions("1.0", "1.1", "2.0")
///         .setDefaultVersion("1.0");
///   }
/// }
/// ```
final class ApiVersionConfigurer {
  /// A configurer with nothing set: no versioning.
  ApiVersionConfigurer();

  final _resolvers = <ApiVersionResolver>[];
  ApiVersionParser? _parser;
  bool? _required;
  String? _defaultVersion;
  final _supported = <String>{};
  var _detectSupported = true;
  bool Function(Comparable<Object?> version)? _supportedPredicate;
  ApiVersionDeprecationHandler? _deprecationHandler;

  /// Reads the version from the request header [headerName].
  ApiVersionConfigurer useRequestHeader(String headerName) =>
      useVersionResolver(HeaderApiVersionResolver(headerName));

  /// Reads the version from the query parameter [paramName].
  ApiVersionConfigurer useQueryParam(String paramName) =>
      useVersionResolver(QueryApiVersionResolver(paramName));

  /// Reads the version from the parameter [paramName] of a media type
  /// compatible with [compatibleMediaType] (`application/vnd.books+json`)
  /// in `Accept`, then in `Content-Type`. An invalid
  /// [compatibleMediaType] is an `InvalidMediaTypeException`.
  ApiVersionConfigurer useMediaTypeParameter(
    String compatibleMediaType,
    String paramName,
  ) => useVersionResolver(
    MediaTypeParamApiVersionResolver(
      MediaType.parse(compatibleMediaType),
      paramName,
    ),
  );

  /// Reads the version from the path segment [index] (`0` for
  /// `/{version}/...`, `1` for `/api/{version}/...`), of every path or of
  /// those [versionedPath] accepts. Without [versionedPath] it never gives
  /// way to a resolver added after it (see [PathApiVersionResolver]).
  ApiVersionConfigurer usePathSegment(
    int index, [
    bool Function(String path)? versionedPath,
  ]) => useVersionResolver(PathApiVersionResolver(index, versionedPath));

  /// Adds [resolver] after those added before.
  ApiVersionConfigurer useVersionResolver(ApiVersionResolver resolver) {
    _resolvers.add(resolver);
    return this;
  }

  /// Parses the versions with [parser]; [SemanticApiVersionParser] by
  /// default.
  ApiVersionConfigurer setVersionParser(ApiVersionParser? parser) {
    _parser = parser;
    return this;
  }

  /// Whether every request must carry a version (a missing one is a
  /// `MissingApiVersionException`, a 400); `true` by default, `false` when
  /// there is a default version. `false`: a request without one gets the
  /// mapping without a version, else the highest.
  ApiVersionConfigurer setVersionRequired(bool required) {
    _required = required;
    return this;
  }

  /// The version of a request that carries none.
  ApiVersionConfigurer setDefaultVersion(String? defaultVersion) {
    _defaultVersion = defaultVersion;
    return this;
  }

  /// Adds served versions to those of the mappings; another version is an
  /// `InvalidApiVersionException`, a 400. A first version that no mapping
  /// names may need to be listed here.
  ApiVersionConfigurer addSupportedVersions(List<String> versions) {
    _supported.addAll(versions);
    return this;
  }

  /// Whether the `version:`s of the mappings are served versions (`true`
  /// by default); `false`: only [addSupportedVersions]'s and the default.
  ApiVersionConfigurer detectSupportedVersions(bool detect) {
    _detectSupported = detect;
    return this;
  }

  /// Decides which versions are served, in place of the supported and
  /// mapped versions.
  ApiVersionConfigurer setSupportedVersionPredicate(
    bool Function(Comparable<Object?> version)? predicate,
  ) {
    _supportedPredicate = predicate;
    return this;
  }

  /// Tells the clients of deprecated versions so
  /// ([StandardApiVersionDeprecationHandler]).
  ApiVersionConfigurer setDeprecationHandler(
    ApiVersionDeprecationHandler handler,
  ) {
    _deprecationHandler = handler;
    return this;
  }

  /// The strategy of these settings, `null` without a resolver (no
  /// versioning). A parser, `required`, a default or supported versions
  /// without a resolver are a `StateError`, as in Spring; so is `required`
  /// with a default version (an `ArgumentError`). The starter calls it.
  ApiVersionStrategy? buildApiVersionStrategy() {
    if (_resolvers.isEmpty) {
      if (_parser != null ||
          _required != null ||
          _defaultVersion != null ||
          _supported.isNotEmpty) {
        throw StateError(
          'API version config customized, but no ApiVersionResolver '
          'provided: set spring.mvc.apiversion.use.* or add one in '
          'WebMvcConfigurer.configureApiVersioning',
        );
      }
      return null;
    }
    final strategy = DefaultApiVersionStrategy(
      _resolvers,
      _parser ?? const SemanticApiVersionParser(),
      versionRequired: _required,
      defaultVersion: _defaultVersion,
      detectSupportedVersions: _detectSupported,
      supportedVersionPredicate: _supportedPredicate,
      deprecationHandler: _deprecationHandler,
    );
    _supported.forEach(strategy.addSupportedVersion);
    return strategy;
  }
}

const _source = 'package:spring_boot_starter_web#ApiVersionAutoConfiguration';

/// The bean of the API version routing, `mvcApiVersionStrategy`
/// ([ApiVersionStrategy]): `spring.mvc.apiversion.*`, then the
/// [ApiVersionResolver], [ApiVersionParser] and
/// [ApiVersionDeprecationHandler] beans, then each `WebMvcConfigurer`'s
/// `configureApiVersioning`. Without a resolver it is a null bean and
/// the requests carry no version. The controllers' router reads it.
///
/// Spring (Java): `WebMvcConfigurationSupport.mvcApiVersionStrategy` with
/// Spring Boot's `WebMvcAutoConfigurationAdapter.configureApiVersioning`.
final apiVersionAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<ApiVersionStrategy>(
    name: 'mvcApiVersionStrategy',
    types: const [ApiVersionStrategy],
    source: _source,
    create: (r) {
      final configurer = ApiVersionConfigurer();
      _applyProperties(configurer, r.dependency<MvcSettings>().apiversion);
      (r.optionalDependencyList<ApiVersionResolver>() ??
              const <ApiVersionResolver>[])
          .forEach(configurer.useVersionResolver);
      if (r.optionalDependency<ApiVersionParser>() case final parser?) {
        configurer.setVersionParser(parser);
      }
      if (r.optionalDependency<ApiVersionDeprecationHandler>()
          case final handler?) {
        configurer.setDeprecationHandler(handler);
      }
      for (final webConfigurer
          in r.optionalDependencyList<WebMvcConfigurer>() ??
              const <WebMvcConfigurer>[]) {
        webConfigurer.configureApiVersioning(configurer);
      }
      return configurer.buildApiVersionStrategy();
    },
  ),
];

// Spring Boot's configureApiVersioning: the settings, then the resolvers
// in the order header, query parameter, media type parameter, path
// segment.
void _applyProperties(
  ApiVersionConfigurer configurer,
  MvcApiversionSettings settings,
) {
  if (settings.required case final required?) {
    configurer.setVersionRequired(required);
  }
  if (settings.defaultVersion case final version?) {
    configurer.setDefaultVersion(version);
  }
  if (settings.supported case final supported?) {
    configurer.addSupportedVersions([
      for (final version in supported)
        if (version.trim().isNotEmpty) version.trim(),
    ]);
  }
  if (settings.detectSupported case final detect?) {
    configurer.detectSupportedVersions(detect);
  }
  final use = settings.use;
  if (use.header case final header? when header.trim().isNotEmpty) {
    configurer.useRequestHeader(header.trim());
  }
  if (use.queryParameter case final name? when name.trim().isNotEmpty) {
    configurer.useQueryParam(name.trim());
  }
  use.mediaTypeParameter.forEach(configurer.useMediaTypeParameter);
  if (use.pathSegment case final index?) {
    configurer.usePathSegment(index);
  }
}

/// Whether [settings] ask for API versioning: any key but `enabled`. The
/// starter fails the start when they do and the version routing is not
/// in the build.
bool asksForApiVersioning(MvcApiversionSettings settings) =>
    settings.required != null ||
    settings.defaultVersion != null ||
    (settings.supported?.isNotEmpty ?? false) ||
    settings.detectSupported != null ||
    settings.use.header != null ||
    settings.use.queryParameter != null ||
    settings.use.pathSegment != null ||
    settings.use.mediaTypeParameter.isNotEmpty;
