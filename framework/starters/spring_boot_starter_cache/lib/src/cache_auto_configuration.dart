import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_cache/src/cache.dart';
import 'package:spring_boot_starter_cache/src/cache_interceptor.dart';
import 'package:spring_boot_starter_cache/src/cache_operation_validator.dart';
import 'package:spring_boot_starter_cache/src/config/cache_properties.dart';
import 'package:spring_boot_starter_cache/src/directory_cache_store.dart';
import 'package:spring_boot_starter_cache/src/disk_cache.dart';
import 'package:spring_boot_starter_cache/src/in_memory_cache.dart';
import 'package:spring_boot_starter_cache/src/no_op_cache.dart';

const _source = 'package:spring_boot_starter_cache#CacheAutoConfiguration';

/// Builds the [CacheManager] that the `spring.cache.*` [properties]
/// describe: the manager the starter creates when the application declares
/// none.
///
/// Applications set the properties and let the starter call it. Call it
/// yourself when you declare your own `CacheManager` bean but still want
/// it configured by the same properties (inject [CacheProperties] and the
/// `Environment`), for example to wrap it.
///
/// - `spring.cache.type`: `generic` gives a [SimpleCacheManager] of
///   [caches] (the `Cache` beans) and is the default when there are any;
///   `simple` gives an [InMemoryCacheManager] and is the default
///   otherwise; `none` gives a [NoOpCacheManager] (nothing is cached).
///   Any other value throws a `StateError`, and so does `generic` without
///   caches.
/// - `spring.cache.cache-names`: a fixed set of caches (`books,authors`,
///   or a YAML list); an annotation naming another cache then fails. When
///   missing or empty, caches are created on demand.
/// - `spring.cache.simple.time-to-live`: how long entries live (`10m`,
///   `30s`, `PT1H`, or milliseconds); none by default, `0` keeps nothing.
/// - `spring.cache.simple.max-size`: the most entries per cache; no limit
///   by default, `0` keeps nothing.
/// - `spring.cache.simple.caches.<name>.time-to-live` / `.max-size`: the
///   same for one cache; what it leaves out comes from the two above. A
///   name with dots goes in brackets, as in any Spring Boot map
///   (`caches[books.byIsbn].max-size`); the plain form is read too. The
///   property may take any relaxed form, the environment variables'
///   included: `SPRING_CACHE_SIMPLE_CACHES_BOOKS_MAX_SIZE` (or
///   `_MAXSIZE`, `_TIME_TO_LIVE`, `_TIMETOLIVE`) sets the cache `books`.
///
/// A negative size or time to live throws an `ArgumentError` naming the
/// property, as Caffeine refuses them; the per-cache ones are checked
/// here too, before their caches exist.
///
/// Each of [customizers] then gets the new manager, in order.
///
/// ```dart
/// // Your own manager bean, still configured by spring.cache.*.
/// @Configuration()
/// class CacheSetup {
///   @Bean()
///   CacheManager cacheManager(
///     CacheProperties properties,
///     Environment environment,
///   ) => cacheManagerFromProperties(properties, environment);
/// }
/// ```
///
/// Spring Boot (Java): `CacheAutoConfiguration` with
/// `GenericCacheConfiguration` / `SimpleCacheConfiguration` /
/// `NoOpCacheConfiguration`.
CacheManager cacheManagerFromProperties(
  CacheProperties properties,
  Environment environment, {
  List<Cache> caches = const [],
  List<CacheManagerCustomizer> customizers = const [],
  CacheStore? store,
  ObjectMapper? mapper,
  Introspector? introspector,
  ResourceLoader? resources,
}) {
  final manager = properties.type == CacheType.disk
      ? _diskCacheManager(
          properties,
          store: store,
          mapper: mapper,
          introspector: introspector ?? Introspector.shared,
          resources: resources,
        )
      : _cacheManager(properties, environment, caches);
  for (final customizer in customizers) {
    customizer.customize(manager);
  }
  return manager;
}

// `spring.cache.type: disk`: entries in [store] (the Flutter starter's in
// the app's `cache` place, else a folder), so they survive a restart.
CacheManager _diskCacheManager(
  CacheProperties properties, {
  required CacheStore? store,
  required ObjectMapper? mapper,
  required Introspector introspector,
  required ResourceLoader? resources,
}) {
  final disk = properties.disk;
  Duration? timeToLive(String key, Duration? value) {
    if (value != null && value.isNegative) {
      throw ArgumentError.value(
        '$value',
        key,
        'must not be negative (0 keeps no entry)',
      );
    }
    return value;
  }

  final cacheNames = [
    for (final name in properties.cacheNames)
      if (name.trim().isNotEmpty) name.trim(),
  ];
  return DiskCacheManager(
    store: store ?? DirectoryCacheStore(disk.directory ?? '.spring/cache'),
    mapper: mapper ?? ObjectMapper(introspector: introspector),
    introspector: introspector,
    resources: resources,
    cacheNames: cacheNames.isEmpty ? null : cacheNames,
    timeToLive: timeToLive('spring.cache.disk.time-to-live', disk.timeToLive),
    timeToLives: {
      for (final MapEntry(:key, :value) in disk.caches.entries)
        key: timeToLive(
          'spring.cache.disk.caches.$key.time-to-live',
          value.timeToLive,
        ),
    },
    maxSize: disk.maxSize?.toBytes(),
    version: disk.version,
  );
}

CacheManager _cacheManager(
  CacheProperties properties,
  Environment environment,
  List<Cache> caches,
) {
  // Boot tries generic first: it applies when there are Cache beans.
  final type =
      properties.type ??
      (caches.isEmpty ? CacheType.simple : CacheType.generic);
  switch (type) {
    case CacheType.none:
      return NoOpCacheManager();
    case CacheType.generic:
      if (caches.isEmpty) {
        throw StateError(
          'spring.cache.type=generic needs at least one Cache bean (the '
          'caches of the manager)',
        );
      }
      return SimpleCacheManager(caches);
    case CacheType.simple:
      break;
    case CacheType.disk:
      throw StateError('spring.cache.type=disk is made by _diskCacheManager');
  }
  // Like Boot's SimpleCacheConfiguration: only a non-empty list fixes the
  // caches (`spring.cache.cache-names=` keeps them dynamic).
  final cacheNames = [
    for (final name in properties.cacheNames)
      if (name.trim().isNotEmpty) name.trim(),
  ];
  // Caffeine refuses a negative maximumSize or expireAfterWrite; 0 keeps
  // nothing in both.
  int? maxSize(String key, int? value) {
    if (value != null && value < 0) {
      throw ArgumentError.value(
        value,
        key,
        'must not be negative (0 keeps no entry)',
      );
    }
    return value;
  }

  Duration? timeToLive(String key, Duration? value) {
    if (value != null && value.isNegative) {
      throw ArgumentError.value(
        '$value',
        key,
        'must not be negative (0 keeps no entry)',
      );
    }
    return value;
  }

  final simple = properties.simple;
  final defaults = CacheSpec(
    timeToLive: timeToLive(
      'spring.cache.simple.time-to-live',
      simple.timeToLive,
    ),
    maxSize: maxSize('spring.cache.simple.max-size', simple.maxSize),
  );
  // The limits of single caches. A configurable environment is read by
  // [_perCacheSpecs], which also understands the names and forms the typed
  // `caches` map cannot (a plain name with dots, `MAXSIZE`); any other
  // environment has the bound map. Checked now, so a wrong value fails the
  // start instead of the first use of the cache.
  final perCache = environment is ConfigurableEnvironment
      ? _perCacheSpecs(environment, maxSize, timeToLive)
      : {
          for (final MapEntry(key: name, value: limits)
              in simple.caches.entries)
            name: CacheSpec(
              timeToLive: timeToLive(
                'spring.cache.simple.caches.$name.time-to-live',
                limits.timeToLive,
              ),
              maxSize: maxSize(
                'spring.cache.simple.caches.$name.max-size',
                limits.maxSize,
              ),
            ),
        };
  CacheSpec? specFor(String name) {
    final own = perCache[name];
    if (own == null) {
      return null;
    }
    return CacheSpec(
      timeToLive: own.timeToLive ?? defaults.timeToLive,
      maxSize: own.maxSize ?? defaults.maxSize,
    );
  }

  return InMemoryCacheManager(
    cacheNames: cacheNames.isEmpty ? null : cacheNames,
    defaultSpec: defaults,
    specFor: specFor,
  );
}

// The properties of a cache's limits, by the relaxed form they are
// compared in: lower case, without `-`, `_` and the `.` an environment
// variable's `_` becomes.
const _perCacheProperties = {
  'maxsize': 'max-size',
  'timetolive': 'time-to-live',
};

// The limits of `spring.cache.simple.caches.<name>.*`, bound as Spring
// Boot binds a map: a cache name with dots in brackets
// (`caches[books.byIsbn].max-size`, in YAML `"[books.byIsbn]":`), or
// written plainly (`caches.prices.eu.max-size`). The property is the
// longest end of the key that is `max-size` or `time-to-live` in a relaxed
// form (`maxSize`, `max_size`, `MAXSIZE`, or `max.size`: the variable
// SPRING_CACHE_SIMPLE_CACHES_BOOKS_MAX_SIZE binds as `books` /
// `max.size`, which the last element alone read as a cache `books.max`
// with a property `size`, ignored); the cache name is all before it. A key
// ending in no such property is ignored, as Boot ignores unknown ones.
// Each value is converted and checked by [maxSize] and [timeToLive], with
// the property as written (an environment variable's as `max-size` /
// `time-to-live`). Of two forms of one property, the first bound wins:
// the binder lists the sources from the highest precedence down.
Map<String, CacheSpec> _perCacheSpecs(
  ConfigurableEnvironment environment,
  int? Function(String key, int? value) maxSize,
  Duration? Function(String key, Duration? value) timeToLive,
) {
  const prefix = 'spring.cache.simple.caches';
  final bound = Binder.get(environment)
      .bind(
        prefix,
        const MapType<String, Map<String, String>>(
          ClassType<String>(),
          MapType<String, String>(ClassType<String>(), ClassType<String>()),
        ),
      )
      .orElse(const {});
  final values = <String, Map<String, (String, String)>>{};
  for (final MapEntry(key: first, value: properties) in bound.entries) {
    for (final MapEntry(key: rest, :value) in properties.entries) {
      if (value.trim().isEmpty) {
        continue;
      }
      final elements = rest.split('.');
      for (var start = 0; start < elements.length; start++) {
        final canonical = elements
            .skip(start)
            .join()
            .toLowerCase()
            .replaceAll(RegExp('[-_]'), '');
        final dashed = _perCacheProperties[canonical];
        if (dashed == null) {
          continue;
        }
        final name = [first, ...elements.take(start)].join('.');
        final key = [
          if (first.contains('.')) '$prefix[$first]' else '$prefix.$first',
          ...elements.take(start),
          if (start == elements.length - 1) elements.last else dashed,
        ].join('.');
        (values[name] ??= {}).putIfAbsent(canonical, () => (key, value));
        break;
      }
    }
  }
  final conversion = environment.conversionService;
  return {
    for (final MapEntry(key: name, value: properties) in values.entries)
      name: CacheSpec(
        timeToLive: switch (properties['timetolive']) {
          (final key, final value) => timeToLive(
            key,
            conversion.convert<Duration>(value),
          ),
          null => null,
        },
        maxSize: switch (properties['maxsize']) {
          (final key, final value) => maxSize(
            key,
            conversion.convert<int>(value),
          ),
          null => null,
        },
      ),
  };
}

/// The bean definitions the starter adds to every application.
///
/// - `cacheManager`, built by [cacheManagerFromProperties], only when the
///   application declares no [CacheManager] and no bean named
///   `cacheResolver` (as in Spring Boot), with the `Cache` and
///   [CacheManagerCustomizer] beans;
/// - `cacheInterceptor`, the [CacheInterceptor] that does the caching; it
///   checks the annotations of a member at its first call, and puts the
///   caches through the `CachePostProcessor` beans (the
///   `transactionAwareCachePostProcessor` of
///   `spring.cache.transaction-aware`, a module of its own, holds the
///   writes of a call inside a transaction until its commit);
/// - `cacheAdvisor`, which applies the interceptor to the members that
///   have cache annotations, at `AdvisorOrder.cache`: inside the retries,
///   outside the transaction.
///
/// The check of every annotation at startup is one of the startup checks
/// ([cacheStartupChecks]).
final cacheAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<CacheManager>(
    name: 'cacheManager',
    // A @Bean method: its bean conditions are decided when it is read.
    factoryMethodName: 'cacheManager',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.cacheManager', [
        ConditionalOnMissingBean(CacheManager),
        ConditionalOnMissingBean.named('cacheResolver'),
      ]),
    ],
    create: (r) => cacheManagerFromProperties(
      r.dependency<CacheProperties>(),
      r.dependency<Environment>(),
      caches: r.optionalDependencyList<Cache>() ?? const [],
      customizers:
          r.optionalDependencyList<CacheManagerCustomizer>() ?? const [],
      store: r.optionalDependency<CacheStore>(),
      mapper: r.optionalDependency<ObjectMapper>(),
      introspector: r.optionalDependency<Introspector>(),
      resources: r.optionalDependency<ResourceLoader>(),
    ),
  ),
  BeanDefinition<CacheInterceptor>(
    name: 'cacheInterceptor',
    types: const [CacheInterceptor, MethodInterceptor],
    source: _source,
    create: (r) {
      _reportMissingTransactionAwareCaches(r);
      return CacheInterceptor(
        beanFactory: r.dependency<BeanFactory>(),
        introspector: r.dependency<Introspector>(),
        // Read at the first expression: an extension's beans are not made
        // with the advice, so the advice wraps them.
        extensions: lazyEvaluationContextExtensions(
          r.provider<EvaluationContextExtension>(),
        ),
        resourceVersion: r.dependency<CacheProperties>().resourceVersion,
      );
    },
  ),
  BeanDefinition<DefaultPointcutAdvisor>(
    name: 'cacheAdvisor',
    types: const [DefaultPointcutAdvisor, PointcutAdvisor, Advisor, Ordered],
    source: _source,
    create: (r) => DefaultPointcutAdvisor(
      const CacheAnnotationPointcut(),
      r.dependency<CacheInterceptor>(),
      order: AdvisorOrder.cache,
    ),
  ),
];

// `spring.cache.transaction-aware` is a build switch: `false` in
// application.yml (or application.properties) without a profile leaves
// the transaction-aware caches out of the build. Set to true only where
// the build does not read it (a profile, the command line, an environment
// variable), it can turn nothing on: said once, at the start.
void _reportMissingTransactionAwareCaches(DependencyResolver r) {
  if (r.containsBeanDefinition('transactionAwareCachePostProcessor')) {
    return;
  }
  final value = r.dependency<Environment>().getProperty(
    'spring.cache.transaction-aware',
  );
  if (value?.trim().toLowerCase() == 'true') {
    _log.warning(
      'spring.cache.transaction-aware is true, but this build has no '
      'transaction-aware caches: set spring.cache.transaction-aware: true '
      '(or leave it out) in application.yml (or application.properties) '
      'without a profile and run build_runner again',
    );
  }
}

const _log = SpringLog('spring.cache');

/// The startup checks of the starter, in the build by
/// `spring.main.startup-checks.enabled` (by default in debug builds only, so a
/// release build ships none of their code):
///
/// - `cacheOperationValidator`, the [CacheOperationValidator] that checks
///   the cache annotations of every proxied bean when it is created, so a
///   wrong annotation stops the start; without it the [CacheInterceptor]
///   finds the mistake at the member's first call.
///
/// Only with a [CacheInterceptor] (the main module's, unless that is
/// excluded). No other bean depends on it. It keeps the source of
/// `CacheAutoConfiguration`, so excluding that by name leaves it out too.
final cacheStartupChecks = <BeanDefinition<Object>>[
  BeanDefinition<CacheOperationValidator>(
    name: 'cacheOperationValidator',
    types: const [CacheOperationValidator, BeanPostProcessor, BeanFactoryAware],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.cacheOperationValidator', [
        startupChecksEnabled,
        ConditionalOnBean(CacheInterceptor),
      ]),
    ],
    create: (r) {
      final factory = r.dependency<BeanFactory>();
      return CacheOperationValidator.lazy(
        () => factory.getBean<CacheInterceptor>(),
      );
    },
  ),
];
