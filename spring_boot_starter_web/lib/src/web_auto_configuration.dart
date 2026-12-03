import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_web/src/api_versioning.dart';
import 'package:spring_boot_starter_web/src/config/config.dart';
import 'package:spring_boot_starter_web/src/config/web_properties.dart';
import 'package:spring_boot_starter_web/src/cors.dart';
import 'package:spring_boot_starter_web/src/dispatcher.dart';
import 'package:spring_boot_starter_web/src/forwarded_headers.dart';
import 'package:spring_boot_starter_web/src/handler_exception_resolver.dart';
import 'package:spring_boot_starter_web/src/handler_mapping_descriptions.dart';
import 'package:spring_boot_starter_web/src/handler_method.dart';
import 'package:spring_boot_starter_web/src/http_session.dart';
import 'package:spring_boot_starter_web/src/isolates/isolate_scaler.dart';
import 'package:spring_boot_starter_web/src/isolates/server_isolate_pool.dart';
import 'package:spring_boot_starter_web/src/isolates/web_server_load.dart';
import 'package:spring_boot_starter_web/src/multipart_resolver.dart';
import 'package:spring_boot_starter_web/src/platform_web_server_stub.dart'
    if (dart.library.io) 'package:spring_boot_starter_web/src/platform_web_server_io.dart'
    as platform;
import 'package:spring_boot_starter_web/src/request_mapping.dart';
import 'package:spring_boot_starter_web/src/response_writer.dart';
import 'package:spring_boot_starter_web/src/static_resources.dart';
import 'package:spring_boot_starter_web/src/web_server.dart';
import 'package:spring_boot_starter_web/src/web_server_lifecycle.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

const _source = 'package:spring_boot_starter_web#WebMvcAutoConfiguration';

// A Flutter app (dart:ui exists): the server listens on 127.0.0.1 unless
// server.address says otherwise, so an app opens no port to the network
// by accident.
const _isFlutter = bool.fromEnvironment('dart.library.ui');

/// The server's settings from the bound `server.*`, as the starter applies
/// them: in a Flutter app the address defaults to `127.0.0.1`, and a test
/// with the `random-port` web environment gets port 0 (a free port).
ServerProperties _serverProperties(DependencyResolver r) =>
    ServerProperties.from(
      r.dependency<ServerSettings>(),
      // Not redundant: `_isFlutter` is only false where analyzed (the VM).
      // ignore: avoid_redundant_argument_values
      defaultAddress: _isFlutter ? '127.0.0.1' : null,
    ).copyWith(
      port:
          r.dependency<WebTestSettings>().webEnvironment?.trim() ==
              'random-port'
          ? 0
          : null,
    );

// The CorsConfigurationSource bean named corsConfigurationSource, the one
// Spring Security's CorsConfigurer takes (CORS_CONFIGURATION_SOURCE_BEAN_NAME),
// so that CORS works the same with and without the security starter;
// beans of the type with other names are left alone (Spring MVC itself
// reads none), and several never fail the start. A bean of that name of
// another type is not CORS rules: ignored here (the security starter
// fails the start on it, as Spring Security).
CorsConfigurationSource? _corsConfigurationSource(DependencyResolver r) {
  const name = 'corsConfigurationSource';
  if (!r.containsBean(name)) {
    return null;
  }
  return switch (r.optionalResource<Object>(name)) {
    final CorsConfigurationSource source => source,
    _ => null,
  };
}

/// The bean definitions the web starter adds to every application that
/// lists it: the server, the request pipeline and their helpers.
///
/// The generator registers them through the starter's auto-configuration
/// module. A bean marked "unless the application declares one" backs off
/// when the application has its own bean of that type. The beans are:
///
/// - `webServerFactory` — `IoWebServerFactory` (`dart:io`) with
///   `server.*` and the `WebServerFactoryCustomizer` beans, unless the
///   application declares a [WebServerFactory];
/// - `responseWriter` — writes results as JSON (the `ObjectMapper`), text,
///   bytes, `ProblemDetail`, server-sent events;
/// - `multipartResolver` — reads `multipart/form-data` uploads
///   (`spring.web.multipart.*`), unless the application declares one;
/// - `requestMappingHandlerMapping` — the controllers, with the
///   `WebMvcConfigurer` beans' interceptors, CORS mappings and argument
///   resolvers, the `CorsConfigurationSource` bean named
///   `corsConfigurationSource`, the [HandlerExceptionResolver] beans and
///   the `mvcApiVersionStrategy` bean of the API version routing (in the
///   build with `spring.mvc.apiversion.enabled: true`);
/// - `resourceHandlerMapping` — the static resources, asked after the
///   controllers: `spring.web.resources.static-locations` under
///   `spring.mvc.static-path-pattern` (unless
///   `spring.web.resources.add-mappings=false`), the welcome page, the
///   mappings of the `WebMvcConfigurer` beans' `addResourceHandlers`;
/// - `webServerLoadSource` — the requests in flight in the isolate's row
///   of the task manager; `serverIsolatePool` (alias `isolateScaler`),
///   with `server.isolates.*` asking for a pool — the isolates that serve
///   the port together, and [IsolateScaler] to change their number; in
///   each of them `serverIsolateWorker`, their side of it;
/// - `httpSessionRepository`, `httpSessionManager`, `httpSessionFilter` —
///   `request.getSession()` (`server.session.*`), sessions in
///   memory unless the application declares an [HttpSessionRepository];
/// - `forwardedHeaderFilter`, with `server.request.header.forwarded.strategy`
///   set to `web-server` or `framework` — [ForwardedHeaderFilter], first of
///   all filters: behind a reverse proxy, the scheme, host, port and client
///   address the proxy forwards, in the form `naming` says, from the
///   proxies of `server.request.header.forwarded.trusted-proxies` only
///   (loopback and private networks by default).
/// - `dispatcherHandler` — the [HttpHandler]: the [WebFilter] beans, then
///   the [HandlerMapping] beans;
/// - `webServerStartStopLifecycle` — starts and stops the server with the
///   context;
/// - `portInUseFailureAnalyzer` — the startup report for a port in use;
/// - `dispatcherHandlersMappingDescriptions` — the handlers of the
///   dispatcher for the actuator's `mappings` endpoint
///   ([DispatcherHandlersMappingDescriptions], `dispatcherHandlers`).
///
/// Spring Boot spreads the same beans over
/// `ServletWebServerFactoryAutoConfiguration` and
/// `WebMvcAutoConfiguration`.
final webMvcAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<WebServerFactory>(
    name: 'webServerFactory',
    // A @Bean method: its bean conditions are decided when it is read.
    factoryMethodName: 'webServerFactory',
    types: const [WebServerFactory, ConfigurableWebServerFactory],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.webServerFactory', [
        ConditionalOnMissingBean(WebServerFactory),
      ]),
    ],
    create: (r) {
      final factory = platform.createPlatformWebServerFactory()
        ..settings = _serverProperties(r);
      for (final customizer
          in r.optionalDependencyList<WebServerFactoryCustomizer>() ??
              const <WebServerFactoryCustomizer>[]) {
        customizer.customize(factory);
      }
      return factory;
    },
  ),
  BeanDefinition<ResponseWriter>(
    name: 'responseWriter',
    source: _source,
    create: (r) {
      final mvc = r.dependency<MvcSettings>();
      return ResponseWriter(
        mapper:
            r.optionalDependency<ObjectMapper>() ??
            ObjectMapper(introspector: r.dependency<Introspector>()),
        messageSource: r.optionalDependency<MessageSource>(),
        asyncTimeout: mvc.async.requestTimeout,
        sseHeartbeat: mvc.sse.heartbeatInterval,
      );
    },
  ),
  BeanDefinition<MultipartResolver>(
    name: 'multipartResolver',
    // A @Bean method: its bean conditions are decided when it is read.
    factoryMethodName: 'multipartResolver',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.multipartResolver', [
        ConditionalOnMissingBean(MultipartResolver),
      ]),
    ],
    create: (r) => MultipartResolver(
      MultipartProperties.from(r.dependency<MultipartSettings>()),
    ),
  ),
  BeanDefinition<RequestMappingHandlerMapping>(
    name: 'requestMappingHandlerMapping',
    types: const [
      RequestMappingHandlerMapping,
      HandlerMapping,
      Ordered,
    ],
    source: _source,
    create: (r) {
      final configurers =
          r.optionalDependencyList<WebMvcConfigurer>() ??
          const <WebMvcConfigurer>[];
      final interceptors = InterceptorRegistry();
      final cors = CorsRegistry();
      // The resolver beans (a library's, which cannot reach a
      // WebMvcConfigurer), then the configurers'.
      final resolvers = <HandlerMethodArgumentResolver>[
        ...?r.optionalDependencyList<HandlerMethodArgumentResolver>(),
      ];
      for (final configurer in configurers) {
        configurer
          ..addInterceptors(interceptors)
          ..addCorsMappings(cors)
          ..addArgumentResolvers(resolvers);
      }
      final versions = r.optionalDependency<ApiVersionStrategy>();
      // Versioning asked for, its routing out of the build: say so rather
      // than serve every request as if unversioned.
      if (versions == null &&
          !r.containsBean('mvcApiVersionStrategy') &&
          asksForApiVersioning(r.dependency<MvcSettings>().apiversion)) {
        throw StateError(
          'spring.mvc.apiversion.* is set, but the API version routing is '
          'not in the build: set spring.mvc.apiversion.enabled: true in '
          'application.yml (or application.properties) and build again',
        );
      }
      return RequestMappingHandlerMapping(
        beanFactory: r.dependency<ListableBeanFactory>(),
        writer: r.dependency<ResponseWriter>(),
        environment: r.dependency<Environment>(),
        argumentResolvers: resolvers,
        interceptors: interceptors.registrations,
        corsSource: cors.isEmpty ? null : cors.toSource(),
        corsConfigurationSource: _corsConfigurationSource(r),
        validator: r.provider<Validator>().getIfUnique(),
        exceptionResolvers:
            r.optionalDependencyList<HandlerExceptionResolver>() ??
            const <HandlerExceptionResolver>[],
        multipartResolver: r.dependency<MultipartResolver>(),
        apiVersionStrategy: versions,
      );
    },
  ),
  BeanDefinition<ResourceHandlerMapping>(
    name: 'resourceHandlerMapping',
    types: const [ResourceHandlerMapping, HandlerMapping, Ordered],
    source: _source,
    create: (r) {
      final resources = r.dependency<WebResourcesSettings>();
      final mvc = r.dependency<MvcSettings>();
      final registry = ResourceHandlerRegistry();
      for (final configurer
          in r.optionalDependencyList<WebMvcConfigurer>() ??
              const <WebMvcConfigurer>[]) {
        configurer.addResourceHandlers(registry);
      }
      final pattern = mvc.staticPathPattern.trim();
      // Spring Boot's addResourceHandlers: the default mapping unless one
      // of the application's has the same pattern.
      if (resources.addMappings && !registry.hasMappingForPattern(pattern)) {
        final cache = resources.cache;
        registry
            .addResourceHandler([pattern])
            .addResourceLocations([
              ...resources.staticLocations,
              for (final contributed
                  in r.optionalDependencyList<StaticResourceLocations>() ??
                      const <StaticResourceLocations>[])
                ...contributed.locations,
            ])
            .setCachePeriod(cache.period?.inSeconds)
            .setCacheControl(_cacheControl(cache.cachecontrol))
            .setUseLastModified(cache.useLastModified)
            .setCompressed(resources.chain.compressed);
      }
      final requestMapping = r.dependency<RequestMappingHandlerMapping>();
      return ResourceHandlerMapping.fromRegistry(
        registry,
        writer: r.dependency<ResponseWriter>(),
        mimeMappings: r.dependency<ServerSettings>().mimeMappings,
        welcomePage: resources.addMappings && pattern == '/**',
        spaFallback: resources.spaFallback,
        directoryIndex: resources.directoryIndex,
        // The global rules, as Spring gives its resource handler mapping
        // the CORS configurations of addCorsMappings.
        corsConfigurationFor: (request) {
          final config =
              requestMapping.corsConfigurationSource?.getCorsConfiguration(
                request,
              ) ??
              requestMapping.corsSource?.getCorsConfiguration(request);
          return config
            ?..validateAllowCredentials()
            ..validateAllowPrivateNetwork();
        },
      );
    },
  ),
  BeanDefinition<HttpSessionRepository>(
    name: 'httpSessionRepository',
    factoryMethodName: 'httpSessionRepository',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.httpSessionRepository', [
        ConditionalOnMissingBean(HttpSessionRepository),
      ]),
    ],
    create: (r) {
      final properties = HttpSessionProperties.from(
        r.dependency<ServerSettings>().session,
      );
      return InMemoryHttpSessionRepository(
        timeout: properties.timeout,
        maxSessions: properties.maxSessions,
      );
    },
  ),
  BeanDefinition<HttpSessionManager>(
    name: 'httpSessionManager',
    source: _source,
    create: (r) => HttpSessionManager(
      r.dependency<HttpSessionRepository>(),
      HttpSessionProperties.from(
        r.dependency<ServerSettings>().session,
        contextPath: _serverProperties(r).contextPath,
      ),
    ),
  ),
  BeanDefinition<ForwardedHeaderFilter>(
    name: 'forwardedHeaderFilter',
    types: const [ForwardedHeaderFilter, WebFilter, Ordered],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.forwardedHeaderFilter', [_OnForwardHeaders()]),
    ],
    create: (r) {
      final forwarded = r.dependency<ServerSettings>().request.header.forwarded;
      final proxies = [
        for (final part in forwarded.trustedProxies ?? const <String>[])
          if (part.trim().isNotEmpty) part.trim(),
      ];
      return ForwardedHeaderFilter(
        naming: forwarded.naming,
        usePrefix: forwarded.usePrefix,
        trustedProxies: proxies.isEmpty ? null : proxies,
      );
    },
  ),
  BeanDefinition<HttpSessionFilter>(
    name: 'httpSessionFilter',
    types: const [HttpSessionFilter, WebFilter, Ordered],
    source: _source,
    create: (r) => HttpSessionFilter(r.dependency<HttpSessionManager>()),
  ),
  BeanDefinition<DispatcherHandler>(
    name: 'dispatcherHandler',
    types: const [DispatcherHandler, HttpHandler],
    source: _source,
    create: (r) {
      final requestMapping = r.dependency<RequestMappingHandlerMapping>();
      final server = _serverProperties(r);
      final mappings =
          r.optionalDependencyList<HandlerMapping>() ??
          <HandlerMapping>[requestMapping];
      return DispatcherHandler(
        filters: r.optionalDependencyList<WebFilter>() ?? const <WebFilter>[],
        handlerMappings: mappings,
        requestMapping: requestMapping,
        writer: r.dependency<ResponseWriter>(),
        contextPath: server.contextPath,
        requestTimeout: server.requestTimeout,
        logRequestDetails: r.dependency<MvcSettings>().logRequestDetails,
      );
    },
  ),
  BeanDefinition<WebServerStartStopLifecycle>(
    name: 'webServerStartStopLifecycle',
    types: const [
      WebServerStartStopLifecycle,
      SmartLifecycle,
      Lifecycle,
      ApplicationContextAware,
      AsyncStartup,
    ],
    source: _source,
    create: (r) => WebServerStartStopLifecycle(
      r.dependency<WebServerFactory>(),
      r.dependency<HttpHandler>(name: 'dispatcherHandler'),
      r.dependency<Environment>(),
      shutdownTimeout: r
          .dependency<LifecycleProperties>()
          .timeoutPerShutdownPhase,
      main: r.dependency<WebMainSettings>(),
      test: r.dependency<WebTestSettings>(),
      serverSettings: r.dependency<ServerSettings>(),
    ),
  ),
  BeanDefinition<WebServerLoadSource>(
    name: 'webServerLoadSource',
    types: const [WebServerLoadSource, IsolateLoadSource],
    source: _source,
    create: (r) =>
        WebServerLoadSource(r.dependency<WebServerStartStopLifecycle>()),
  ),
  BeanDefinition<ServerIsolatePool>(
    name: 'serverIsolatePool',
    aliases: const ['isolateScaler'],
    types: const [
      ServerIsolatePool,
      IsolateScaler,
      IsolateLoadSource,
      SmartLifecycle,
      Lifecycle,
      AsyncStartup,
      PrimaryIsolateHandler,
    ],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.serverIsolatePool', [_OnIsolatePool()]),
    ],
    create: (r) {
      final beans = r.dependency<ConfigurableListableBeanFactory>();
      return createServerIsolatePool(
        settings: r.dependency<ServerSettings>().isolates,
        lifecycle: r.dependency<WebServerStartStopLifecycle>(),
        reports: r.dependency<IsolateReports>(),
        sampler: r.dependency<IsolateLoadSampler>(),
        // Looked up when asked: the pool is one of its handlers.
        primary: r.provider<PrimaryIsolate>().getIfAvailable,
        launch: r.optionalDependency<ApplicationLaunch>(),
        policy: r.optionalDependency<IsolateScalingPolicy>(),
        // The beans that exist when the pool grows, whatever type they
        // were declared with (an in-memory session repository is declared
        // as a repository).
        localState: () => [
          for (final name in beans.singletonNames)
            if (beans.getSingleton(name) case final IsolateLocalState bean)
              bean,
        ],
      );
    },
  ),
  BeanDefinition<ServerIsolateWorker>(
    name: 'serverIsolateWorker',
    // The same name in every isolate: the pool in the first, its side
    // of it in the others.
    aliases: const ['isolateScaler'],
    types: const [
      ServerIsolateWorker,
      IsolateScaler,
      SmartLifecycle,
      Lifecycle,
      ApplicationContextAware,
    ],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.serverIsolateWorker', [_OnServerIsolate()]),
    ],
    create: (r) => createServerIsolateWorker(
      lifecycle: r.dependency<WebServerStartStopLifecycle>(),
      loads: r.dependency<IsolateLoads>(),
      reports: r.dependency<IsolateReports>(),
    ),
  ),
  BeanDefinition<PortInUseFailureAnalyzer>(
    name: 'portInUseFailureAnalyzer',
    types: const [PortInUseFailureAnalyzer, FailureAnalyzer],
    source: _source,
    create: (_) => const PortInUseFailureAnalyzer(),
  ),
  BeanDefinition<DispatcherHandlersMappingDescriptions>(
    name: 'dispatcherHandlersMappingDescriptions',
    types: const [DispatcherHandlersMappingDescriptions, MappingDescriptions],
    source: _source,
    create: (r) {
      // Asked when the mappings are read: the dispatcher needs every
      // handler mapping, which may read the descriptions themselves.
      final dispatcher = r.provider<DispatcherHandler>();
      return DispatcherHandlersMappingDescriptions(dispatcher.getIfUnique);
    },
  ),
];

// Spring Boot's Cachecontrol.toHttpCacheControl: no-store, else no-cache,
// else max-age, then the other directives; null when none is set.
CacheControl? _cacheControl(WebResourcesCacheControlSettings settings) {
  final CacheControl control;
  if (settings.noStore ?? false) {
    control = CacheControl.noStore();
  } else if (settings.noCache ?? false) {
    control = CacheControl.noCache();
  } else if (settings.maxAge case final maxAge?) {
    control = CacheControl.maxAge(maxAge);
  } else {
    control = CacheControl.empty();
  }
  if (settings.mustRevalidate ?? false) {
    control.mustRevalidate();
  }
  if (settings.noTransform ?? false) {
    control.noTransform();
  }
  if (settings.cachePublic ?? false) {
    control.cachePublic();
  }
  if (settings.cachePrivate ?? false) {
    control.cachePrivate();
  }
  if (settings.proxyRevalidate ?? false) {
    control.proxyRevalidate();
  }
  if (settings.staleWhileRevalidate case final value?) {
    control.staleWhileRevalidate(value);
  }
  if (settings.staleIfError case final value?) {
    control.staleIfError(value);
  }
  if (settings.sMaxAge case final value?) {
    control.sMaxAge(value);
  }
  return control.headerValue == null ? null : control;
}

// The pool of isolates: in the application's first isolate, when
// `server.isolates.*` ask for one.
final class _OnIsolatePool implements Condition {
  const _OnIsolatePool();

  @override
  bool matches(ConditionContext context) =>
      IsolateInfo.current.primary &&
      !isServerIsolate &&
      bindServerSettings(context.environment).isolates.pooled;

  @override
  String toString() => 'server.isolates ask for a pool';
}

// The pool's side in an isolate a pool started.
final class _OnServerIsolate implements Condition {
  const _OnServerIsolate();

  @override
  bool matches(ConditionContext context) => isServerIsolate;

  @override
  String toString() => 'an isolate of the server pool';
}

// server.request.header.forwarded.strategy=web-server or framework. The
// condition is decided before any bean exists, so it binds the setting
// itself; another value than none, web-server and framework stops the
// start.
final class _OnForwardHeaders implements Condition {
  const _OnForwardHeaders();

  @override
  bool matches(ConditionContext context) => switch (bindServerSettings(
    context.environment,
  ).request.header.forwarded.strategy) {
    ForwardedHeaderStrategy.none => false,
    ForwardedHeaderStrategy.webServer ||
    ForwardedHeaderStrategy.framework => true,
  };

  @override
  String toString() =>
      'server.request.header.forwarded.strategy is web-server or framework';
}
