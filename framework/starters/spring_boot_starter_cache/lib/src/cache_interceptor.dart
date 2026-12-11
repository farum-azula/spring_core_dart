import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_cache/src/annotations.dart';
import 'package:spring_boot_starter_cache/src/cache.dart';
import 'package:spring_boot_starter_cache/src/cache_error_handler.dart';
import 'package:spring_boot_starter_cache/src/cache_expression_root.dart';
import 'package:spring_boot_starter_cache/src/cache_operation.dart';
import 'package:spring_boot_starter_cache/src/cache_post_processor.dart';
import 'package:spring_boot_starter_cache/src/cache_resolver.dart';
import 'package:spring_boot_starter_cache/src/caching_configurer.dart';
import 'package:spring_boot_starter_cache/src/key_generator.dart';

const _log = SpringLog('spring.cache');

/// The rule that picks which bean methods the [CacheInterceptor] wraps:
/// those with `@Cacheable`, `@CachePut`, `@CacheEvict` or `@Caching`, on
/// the method or, for public methods, on its class.
///
/// The starter pairs it with the interceptor in an advisor, so the
/// generated proxies run the cache logic only around those methods.
/// Applications do not use it, unless they set caching up without the
/// starter's auto-configuration.
///
/// ```dart
/// // Caching without the auto-configuration: apply the interceptor to the
/// // annotated methods of proxied beans.
/// DefaultPointcutAdvisor(const CacheAnnotationPointcut(), interceptor);
/// ```
///
/// Spring (Java):
/// ```java
/// // Registered by @EnableCaching (BeanFactoryCacheOperationSourceAdvisor).
/// ```
final class CacheAnnotationPointcut implements AnnotationPointcut {
  /// The pointcut; it has no settings.
  const CacheAnnotationPointcut();

  /// The annotations this pointcut matches; the generator reads them to
  /// give a proxy class only to the beans that carry one.
  static const List<Type> annotationTypes = [
    Cacheable,
    CachePut,
    CacheEvict,
    Caching,
  ];

  /// Whether [annotation] is a `@Cacheable`, `@CachePut`, `@CacheEvict`
  /// or `@Caching`.
  static bool isCacheAnnotation(Object annotation) =>
      AnnotationCacheOperationSource.isCacheAnnotation(annotation);

  @override
  bool matches(MethodSignature signature, String beanName) =>
      AnnotationCacheOperationSource.cacheAnnotationsOf(signature).isNotEmpty;

  @override
  String toString() => 'CacheAnnotationPointcut';
}

/// The code that runs around every call of a cached method and does what
/// its cache annotations say.
///
/// For one call it:
///
/// 1. removes the entries of `@CacheEvict(beforeInvocation: true)`;
/// 2. looks the `@Cacheable` key up and, on a hit, returns the stored value
///    without running the method (unless a `@CachePut` on the same method
///    forces the call);
/// 3. otherwise runs the method, stores the result for `@Cacheable` (unless
///    its `unless` says no) and for `@CachePut`;
/// 4. removes the entries of the other `@CacheEvict` annotations, after a hit
///    too;
/// 5. when the method throws instead (or its `Future` fails), removes what
///    steps 3 and 4 would have written before the caller gets the error:
///    the key of each `@CachePut` and the entries of each `@CacheEvict`
///    (`@Cacheable` stores nothing). A key that reads `#result`, which a
///    failed call does not have, clears the caches of its operation; a
///    `condition` that reads `#result` counts as passing, one that does
///    not is evaluated as after a normal return, and `unless` is not
///    read. Spring skips steps 3 and 4 after an exception: here the
///    advice is outside the transaction, so the error may come after the
///    method's transaction has committed (an `afterCommit` callback that
///    threw, a `COMMIT` whose answer was lost), and an entry left in place
///    would answer with the data as it was until it expires.
///
/// For a method returning a `Future`, the value is stored when the future
/// completes (errors are never stored) and a hit returns a completed
/// future; every error, even of a SpEL expression, comes through the
/// future. Errors thrown by a cache go to the [errorHandler], which by
/// default rethrows them to the caller; in step 5 the caller gets the
/// method's error, and what the handler throws again is logged to
/// `spring.cache` (the cache's name and the type of the key, never the
/// key).
///
/// The `key`, `condition` and `unless` expressions read the arguments, the
/// [CacheExpressionRoot], `#result` and the names of the [extensions]. An
/// operation's compiled form of an expression (the build writes it for the
/// annotations) runs instead of the interpreter; when it throws, the
/// interpreter evaluates the text, and its value or its error is the
/// answer.
///
/// The caches an operation uses are those its resolver gives, each through
/// the [cachePostProcessors] once. The starter's advisor sits outside the
/// transaction advice (`AdvisorOrder.cache`): a hit opens no transaction,
/// and the method's own transaction has committed before step 3 stores its
/// result. When the call runs inside a transaction it joins, the
/// `TransactionAwareCachePostProcessor` (`spring.cache.transaction-aware`)
/// has put every cache behind a `TransactionAwareCacheDecorator`, so the
/// puts, evictions and clears of steps 1, 3, 4 and 5 wait for that
/// transaction to end (step 5's are made whether it commits or not);
/// callers whose caches tell readers apart ([ReaderScopingCache], callers
/// in different transactions) do not share a `sync` computation.
///
/// The starter creates it as a bean and applies it with a
/// [CacheAnnotationPointcut]; applications never call it. Its defaults
/// ([cacheManager], [cacheResolver], [keyGenerator], [errorHandler]) are
/// the ones passed in, else those of the `CachingConfigurer` bean, else
/// the `CacheManager` bean, a [SimpleCacheResolver], [SimpleKeyGenerator]
/// and [SimpleCacheErrorHandler]. Build one yourself only to use caching
/// without the auto-configuration:
///
/// ```dart
/// // A hand-made setup: caches in memory, applied to annotated methods.
/// final interceptor = CacheInterceptor(
///   cacheManager: InMemoryCacheManager(),
/// );
/// final advisor =
///     DefaultPointcutAdvisor(const CacheAnnotationPointcut(), interceptor);
/// ```
///
/// Spring (Java):
/// ```java
/// CacheInterceptor interceptor = new CacheInterceptor();
/// interceptor.setCacheManager(new ConcurrentMapCacheManager());
/// interceptor.setCacheOperationSource(new AnnotationCacheOperationSource());
/// ```
final class CacheInterceptor implements MethodInterceptor {
  /// An interceptor with the given defaults; every argument is optional.
  ///
  /// `cacheManager`, `cacheResolver`, `keyGenerator` and `errorHandler`
  /// override the defaults described above. [beanFactory] is where the
  /// bean names in annotations (`cacheManager: 'sessionCaches'`), the
  /// `CachingConfigurer` and the `CacheManager` bean are found; without it,
  /// pass a `cacheManager`. [introspector] lets SpEL read properties of
  /// `@Introspected` arguments (`#book.isbn`); `cacheOperationSource` and
  /// `parser` replace how the operations and expressions are read (a
  /// parser other than a `SpelExpressionParser` with the default operation
  /// limit leaves every expression to it, compiled or not). [extensions]
  /// add their names to the expressions. `cachePostProcessors` replace the
  /// `CachePostProcessor` beans of [beanFactory] (see
  /// [cachePostProcessors]).
  CacheInterceptor({
    this._cacheManager,
    this._cacheResolver,
    this._keyGenerator,
    this._errorHandler,
    this.beanFactory,
    CacheOperationSource? cacheOperationSource,
    Introspector? introspector,
    ExpressionParser? parser,
    this.extensions = const [],
    this.resourceVersion = false,
    this._cachePostProcessors,
  }) : cacheOperationSource =
           cacheOperationSource ?? AnnotationCacheOperationSource(),
       introspector = introspector ?? Introspector.shared,
       _parser = parser ?? SpelExpressionParser();

  /// Whether the default key generator keys a `VersionedResource` by its
  /// content's version too (`spring.cache.resource-version`).
  final bool resourceVersion;

  /// The container in which bean names from annotations, the
  /// `CachingConfigurer` and the `CacheManager` bean are looked up; `null`
  /// when the interceptor was built without one.
  final BeanFactory? beanFactory;

  /// Gives the operations to apply around a method: by default those of
  /// its annotations.
  final CacheOperationSource cacheOperationSource;

  /// The generated accessors that let SpEL read properties and call
  /// methods of `@Introspected` classes (`#book.isbn`).
  final Introspector introspector;

  /// The extensions whose names the expressions read, in order (the
  /// `EvaluationContextExtension` beans).
  final List<EvaluationContextExtension> extensions;

  final ExpressionParser _parser;

  // Whether the compiled forms run: the parser is the one they stand for.
  late final bool _compiles = switch (_parser) {
    SpelExpressionParser(:final configuration) =>
      configuration.allowsCompiledExpressions,
    _ => false,
  };

  CacheManager? _cacheManager;
  CacheResolver? _cacheResolver;
  KeyGenerator? _keyGenerator;
  CacheErrorHandler? _errorHandler;
  List<CachePostProcessor>? _cachePostProcessors;
  var _configured = false;
  final _expressions = <String, Expression>{};
  final _operations = Map<MethodSignature, List<CacheOperation>>.identity();
  final _resolvers = Map<CacheOperation, CacheResolver>.identity();
  final _keyGenerators = Map<CacheOperation, KeyGenerator>.identity();
  final _inFlight = <(String, Object?, Object?), Future<Object?>>{};
  final _postProcessed = Expando<Cache>('post-processed caches');

  // Takes what the CachingConfigurer bean (if any) provides for the
  // defaults that were not passed in, once.
  void _configure() {
    if (_configured) {
      return;
    }
    _configured = true;
    final configurer = beanFactory?.findBean<CachingConfigurer>();
    if (configurer == null) {
      return;
    }
    _cacheResolver ??= configurer.cacheResolver();
    _cacheManager ??= configurer.cacheManager();
    _keyGenerator ??= configurer.keyGenerator();
    _errorHandler ??= configurer.errorHandler();
  }

  /// The cache manager of operations that name none: the one passed in,
  /// else the `CachingConfigurer`'s, else the `CacheManager` bean. Throws a
  /// `StateError` when there is neither a manager nor a [beanFactory].
  CacheManager get cacheManager {
    _configure();
    return _cacheManager ??= switch (beanFactory) {
      final factory? => factory.getBean<CacheManager>(),
      null => throw StateError(
        'CacheInterceptor has no cache manager: pass one or a bean factory',
      ),
    };
  }

  /// The cache resolver of operations that name neither a manager nor a
  /// resolver: the one passed in, else the `CachingConfigurer`'s, else a
  /// [SimpleCacheResolver] of [cacheManager].
  CacheResolver get cacheResolver {
    _configure();
    return _cacheResolver ??= SimpleCacheResolver(cacheManager);
  }

  /// The key generator of operations with neither `key` nor
  /// `keyGenerator`: the one passed in, else the `CachingConfigurer`'s,
  /// else [SimpleKeyGenerator].
  KeyGenerator get keyGenerator {
    _configure();
    return _keyGenerator ??= SimpleKeyGenerator(
      resourceVersion: resourceVersion,
    );
  }

  /// What happens when a cache throws: the handler passed in, else the
  /// `CachingConfigurer`'s, else [SimpleCacheErrorHandler], which rethrows.
  CacheErrorHandler get errorHandler {
    _configure();
    return _errorHandler ??= const SimpleCacheErrorHandler();
  }

  /// What changes the caches the operations use, in order (see
  /// [CachePostProcessor]): the ones passed in, else the
  /// `CachePostProcessor` beans of [beanFactory], looked up at the first
  /// call (the starter's `transactionAwareCachePostProcessor` among them,
  /// unless `spring.cache.transaction-aware` is `false`); empty without
  /// either.
  List<CachePostProcessor> get cachePostProcessors => _cachePostProcessors ??=
      beanFactory?.getBeanProvider<CachePostProcessor>().orderedList() ??
      const [];

  // [cache] as the operations use it: through every CachePostProcessor,
  // once per cache.
  Cache _postProcess(Cache cache) {
    final processors = cachePostProcessors;
    if (processors.isEmpty) {
      return cache;
    }
    if (_postProcessed[cache] case final processed?) {
      return processed;
    }
    var processed = cache;
    for (final processor in processors) {
      processed = processor.postProcessCache(processed, errorHandler);
    }
    return _postProcessed[cache] = processed;
  }

  /// The cache operations of the member [signature], checked; empty when
  /// it has none. Computed once per member.
  ///
  /// Throws a `StateError` naming the member for a wrong combination of
  /// settings (see [AnnotationCacheOperationSource]) and for an operation
  /// without cache names when no resolver can pick the caches.
  /// `CacheOperationValidator` calls it for every annotated member when the
  /// bean is created, so these mistakes fail the startup.
  List<CacheOperation> cacheOperations(MethodSignature signature) =>
      _operations[signature] ??= _validate(signature);

  List<CacheOperation> _validate(MethodSignature signature) {
    final operations = cacheOperationSource.getCacheOperations(signature);
    for (final operation in operations) {
      if (operation.cacheNames.isEmpty && !_resolvesWithoutNames(operation)) {
        throw StateError(
          'No cache names for ${operation.description}: name them in the '
          "annotation (@${operation.annotation}('books')) or in @CacheConfig "
          'on the class, or give a cacheResolver',
        );
      }
      _checkWaits(signature, operation);
    }
    return operations;
  }

  // A method that does not return a Future cannot wait for a store that
  // answers later: found at the start, for the caches a name and a manager
  // give (a resolver of the app's own picks them only when called).
  void _checkWaits(MethodSignature signature, CacheOperation operation) {
    final returns = signature.returnType;
    if (returns.startsWith('Future') || operation.cacheResolver != null) {
      return;
    }
    final CacheManager manager;
    try {
      if (operation.cacheManager case final name?) {
        manager = _bean<CacheManager>(name, 'CacheManager');
      } else {
        _configure();
        if (_cacheResolver case final resolver?
            when resolver is! SimpleCacheResolver) {
          return;
        }
        manager = cacheManager;
      }
    } on Object {
      return; // no manager yet: the call says what is missing
    }
    for (final name in operation.cacheNames) {
      final cache = manager.getCache(name);
      if (cache is AsyncCache && !cache.answersSynchronously) {
        throw StateError(
          '${operation.description} returns $returns, not a Future, but the '
          "cache '$name' keeps its entries where they are read later "
          '(${cache.runtimeType}): make the method return a Future, or '
          'give it a cache in memory',
        );
      }
    }
  }

  // A resolver other than SimpleCacheResolver may pick caches by itself.
  bool _resolvesWithoutNames(CacheOperation operation) {
    if (operation.cacheResolver != null) {
      return true;
    }
    if (operation.cacheManager != null) {
      return false;
    }
    _configure();
    final resolver = _cacheResolver;
    return resolver != null && resolver is! SimpleCacheResolver;
  }

  @override
  Object? invoke(MethodInvocation invocation) {
    if (invocation is AsyncMethodInvocation) {
      // An async member fails through its Future, not synchronously: also
      // for an invalid annotation (a release build has no start-up check),
      // an invalid SpEL key or condition, or a failing cache.
      try {
        final operations = cacheOperations(invocation.signature);
        if (operations.isEmpty) {
          return invocation.proceed();
        }
        return _invoke(invocation, operations, isAsync: true);
      } on Object catch (error, stackTrace) {
        return Future<Object?>.error(error, stackTrace);
      }
    }
    final operations = cacheOperations(invocation.signature);
    if (operations.isEmpty) {
      return invocation.proceed();
    }
    return _invoke(invocation, operations, isAsync: false);
  }

  Object? _invoke(
    MethodInvocation invocation,
    List<CacheOperation> operations, {
    required bool isAsync,
  }) {
    final call = _Call(this, invocation, operations);

    for (final operation in operations) {
      if (operation is CacheEvictOperation &&
          operation.beforeInvocation &&
          call.condition(operation)) {
        call.evict(operation);
      }
    }

    final cacheables = [
      for (final operation in operations)
        if (operation is CacheableOperation && call.condition(operation))
          operation,
    ];
    final keys = {
      for (final operation in cacheables) operation: call.key(operation),
    };
    if (isAsync) {
      // Spring's sync=true: one computation per key for concurrent callers,
      // the store's read included (one that answers later is waited for
      // before the method would run).
      if (_syncKey(call, cacheables, keys) case final key?) {
        if (_inFlight[key] case final pending?) {
          return pending;
        }
        final result = _search(
          invocation,
          call,
          cacheables,
          keys,
          isAsync: true,
        );
        if (result is Future<Object?>) {
          _inFlight[key] = result;
          // Block bodies: returning the removed future would adopt its error.
          unawaited(
            result.then<void>(
              (_) {
                unawaited(_inFlight.remove(key));
              },
              onError: (Object _) {
                unawaited(_inFlight.remove(key));
              },
            ),
          );
        }
        return result;
      }
    }
    return _search(invocation, call, cacheables, keys, isAsync: isAsync);
  }

  // The key of a sync=true @Cacheable as its cache keeps it: one that adds
  // the caller to it must not hand one caller the answer another one is
  // waiting for. With whom the caller reads as, for a cache that tells
  // readers apart (the transaction the call runs in: what a transaction
  // computes may read what it has not committed, so only its own calls
  // share it). `null` for any other call.
  (String, Object?, Object?)? _syncKey(
    _Call call,
    List<CacheableOperation> cacheables,
    Map<CacheableOperation, Object?> keys,
  ) {
    final single = cacheables.singleOrNull;
    if (single == null || !single.sync) {
      return null;
    }
    final cache = call.caches(single).first;
    final key = keys[single];
    return (
      cache.name,
      cache is KeyScopingCache ? cache.storedKey(key) : key,
      cache is ReaderScopingCache ? cache.readerScope : null,
    );
  }

  Object? _search(
    MethodInvocation invocation,
    _Call call,
    List<CacheableOperation> cacheables,
    Map<CacheableOperation, Object?> keys, {
    required bool isAsync,
  }) {
    // A store that answers later (AsyncCache) is waited for: only a
    // method that returns a Future can wait.
    if (isAsync &&
        cacheables.any(
          (operation) => call.caches(operation).any((c) => c is AsyncCache),
        )) {
      return _retrieve(call, cacheables, keys).then(
        (hit) => _afterSearch(invocation, call, keys, hit, isAsync: true),
      );
    }
    ValueWrapper? hit;
    search:
    for (final operation in cacheables) {
      for (final cache in call.caches(operation)) {
        hit = call.get(cache, keys[operation]);
        if (hit != null) {
          break search;
        }
      }
    }
    return _afterSearch(invocation, call, keys, hit, isAsync: isAsync);
  }

  // The caches of [cacheables] in order, each waited for when it answers
  // later; the first entry found.
  Future<ValueWrapper?> _retrieve(
    _Call call,
    List<CacheableOperation> cacheables,
    Map<CacheableOperation, Object?> keys,
  ) async {
    for (final operation in cacheables) {
      for (final cache in call.caches(operation)) {
        final hit = cache is AsyncCache
            ? await call.retrieve(cache, keys[operation])
            : call.get(cache, keys[operation]);
        if (hit != null) {
          return hit;
        }
      }
    }
    return null;
  }

  Object? _afterSearch(
    MethodInvocation invocation,
    _Call call,
    Map<CacheableOperation, Object?> keys,
    ValueWrapper? hit, {
    required bool isAsync,
  }) {
    if (hit != null && !call.putForcesTheCall) {
      call.afterInvocation(hit.value);
      return isAsync ? Future<Object?>.syncValue(hit.value) : hit.value;
    }
    if (hit == null) {
      call.missed = keys;
    }
    return _proceed(invocation, call);
  }

  // Runs the method, then what follows its result or its error. A function
  // of its own, so the hits do not run one with a try; nothing in it is
  // captured by a closure, so a call that succeeds allocates no context:
  // what runs once a Future completes is given to `chain` as tear-offs of
  // the call.
  Object? _proceed(MethodInvocation invocation, _Call call) {
    final Object? result;
    try {
      result = invocation.proceed();
    } on Object catch (error) {
      call.afterFailure(error);
      rethrow;
    }
    if (invocation is AsyncMethodInvocation && result is Future) {
      return invocation.chain(
        result as Future<Object?>,
        onValue: call.afterInvocation,
        onError: call.afterFailure,
      );
    }
    call.afterInvocation(result);
    return result;
  }

  Expression _expression(String text) =>
      _expressions[text] ??= _parser.parseExpression(text);

  CacheResolver _resolverFor(CacheOperation operation) =>
      _resolvers[operation] ??= switch (operation) {
        CacheOperation(cacheResolver: final name?) => _bean<CacheResolver>(
          name,
          'CacheResolver',
        ),
        CacheOperation(cacheManager: final name?) => SimpleCacheResolver(
          _bean<CacheManager>(name, 'CacheManager'),
        ),
        _ => cacheResolver,
      };

  KeyGenerator _keyGeneratorFor(CacheOperation operation) =>
      _keyGenerators[operation] ??= switch (operation.keyGenerator) {
        final name? => _bean<KeyGenerator>(name, 'KeyGenerator'),
        null => keyGenerator,
      };

  T _bean<T extends Object>(String name, String kind) {
    final factory = beanFactory;
    if (factory == null) {
      throw StateError("No bean factory to look up the $kind bean '$name'");
    }
    final bean = factory.getBeanByName(name);
    if (bean is! T) {
      throw StateError("Bean '$name' is not a $kind");
    }
    return bean;
  }
}

// One cache operation of one call, for resolvers.
final class _Context implements CacheOperationInvocationContext {
  _Context(this.operation, this._invocation);

  @override
  final CacheOperation operation;

  final MethodInvocation _invocation;

  @override
  Object get target => _invocation.target;

  @override
  MethodSignature get method => _invocation.signature;

  @override
  List<Object?> get args => _invocation.args;
}

// One intercepted call: evaluates the SpEL of its operations, resolves
// their caches and routes cache errors to the error handler.
final class _Call {
  _Call(this._interceptor, this._invocation, this._operations);

  final CacheInterceptor _interceptor;
  final MethodInvocation _invocation;
  final List<CacheOperation> _operations;
  final _caches = Map<CacheOperation, List<Cache>>.identity();

  // The keys of the @Cacheable operations that missed, whose caches get the
  // method's result; none after a hit.
  Map<CacheableOperation, Object?> missed = const {};

  bool condition(CacheOperation operation, [_Result? result]) =>
      operation.condition == null ||
      _evaluate(
            operation.condition!,
            operation.compiledCondition,
            operation,
            result,
          ) ==
          true;

  // The condition without a result, before the call or after it failed: an
  // expression reading `#result` counts as passing (Spring's
  // VariableNotAvailableException).
  bool conditionBeforeInvocation(CacheOperation operation) {
    final text = operation.condition;
    return text == null || _readsResult.hasMatch(text) || condition(operation);
  }

  static final _readsResult = RegExp(r'#result\b');

  // Like Spring's hasCachePut: a @CachePut whose condition already fails
  // does not force the call (one needing #result is assumed to pass). A
  // loop, not `any`: no closure for each call.
  bool get putForcesTheCall {
    for (final operation in _operations) {
      if (operation is CachePutOperation &&
          conditionBeforeInvocation(operation)) {
        return true;
      }
    }
    return false;
  }

  bool unless(CacheOperation operation, _Result result) {
    final (unless, compiled) = switch (operation) {
      CacheableOperation(:final unless, :final compiledUnless) ||
      CachePutOperation(
        :final unless,
        :final compiledUnless,
      ) => (unless, compiledUnless),
      CacheEvictOperation() => (null, null),
    };
    return unless != null &&
        _evaluate(unless, compiled, operation, result) == true;
  }

  Object key(CacheOperation operation, [_Result? result]) {
    final key = switch (operation.key) {
      final key? => _evaluate(key, operation.compiledKey, operation, result),
      null =>
        _interceptor
            ._keyGeneratorFor(operation)
            .generate(
              _invocation.target,
              _invocation.signature,
              _invocation.args,
            ),
    };
    // Like Spring's CacheAspectSupport.generateKey.
    return key ??
        (throw ArgumentError(
          'Null key returned for cache operation ${operation.description}: '
          'the key expression or key generator gave null',
        ));
  }

  List<Cache> caches(CacheOperation operation) =>
      _caches[operation] ??= _resolve(operation);

  List<Cache> _resolve(CacheOperation operation) {
    final resolver = _interceptor._resolverFor(operation);
    final caches = [
      for (final cache in resolver.resolveCaches(
        _Context(operation, _invocation),
      ))
        _interceptor._postProcess(cache),
    ];
    if (caches.isEmpty) {
      throw StateError(
        'No cache could be resolved for ${operation.description} using '
        'resolver $resolver: at least one cache is needed per operation',
      );
    }
    return caches;
  }

  Future<ValueWrapper?> retrieve(AsyncCache cache, Object? key) async {
    try {
      return await cache.retrieve(key);
    } on Object catch (error, stackTrace) {
      final Cache plain = cache;
      _interceptor.errorHandler.handleCacheGetError(
        error,
        stackTrace,
        cache,
        plain is KeyScopingCache ? plain.storedKey(key) : key,
      );
      return null; // handled: a miss
    }
  }

  ValueWrapper? get(Cache cache, Object? key) {
    try {
      return cache.get(key);
    } on Object catch (error, stackTrace) {
      _interceptor.errorHandler.handleCacheGetError(
        error,
        stackTrace,
        cache,
        cache is KeyScopingCache ? cache.storedKey(key) : key,
      );
      return null; // handled: a miss
    }
  }

  void _put(Cache cache, Object? key, Object? value) {
    try {
      cache.put(key, value);
    } on Object catch (error, stackTrace) {
      _interceptor.errorHandler.handleCachePutError(
        error,
        stackTrace,
        cache,
        cache is KeyScopingCache ? cache.storedKey(key) : key,
        value,
      );
    }
  }

  void evict(CacheEvictOperation operation, [_Result? result]) {
    final caches = this.caches(operation);
    if (operation.cacheWide) {
      // A loop, not forEach with a tear-off: no closure for each call.
      // ignore: prefer_foreach
      for (final cache in caches) {
        _clear(cache);
      }
      return;
    }
    final key = this.key(operation, result);
    for (final cache in caches) {
      _evict(cache, key);
    }
  }

  void _clear(Cache cache) {
    try {
      cache.clear();
    } on Object catch (error, stackTrace) {
      _interceptor.errorHandler.handleCacheClearError(error, stackTrace, cache);
    }
  }

  void _evict(Cache cache, Object key) {
    try {
      cache.evict(key);
    } on Object catch (error, stackTrace) {
      _interceptor.errorHandler.handleCacheEvictError(
        error,
        stackTrace,
        cache,
        key,
      );
    }
  }

  // After the method threw [error] (or its Future failed with it), before
  // the caller gets it: what the @CachePut and @CacheEvict operations would
  // have written after a normal return is evicted, since the call may have
  // changed what their entries hold. Spring skips them after an exception;
  // but this advice is outside the transaction (AdvisorOrder.cache), so
  // the error may come after the method's transaction has committed: an
  // afterCommit callback that threw, a COMMIT whose answer was lost (a
  // TransactionSystemException).
  //
  // After any error, not only those: no way of telling them apart from here
  // is precise. A transaction of the method's own has ended, committed or
  // not, before its error reaches this advice; the method may commit
  // transactions of its own (a TransactionTemplate), change a remote
  // service before it fails, or join a transaction that still commits (an
  // error of noRollbackFor that the caller catches). An eviction too many
  // costs a miss; an entry left stale answers until it expires, and the
  // in-memory caches keep their entries without end by default.
  //
  // Only an entry whose key the arguments give: an error the caller causes
  // (invalid input failing method validation, which runs inside this
  // advice) must not empty a cache, or every request of an anonymous client
  // would send the load to the database. A key that reads `#result` and an
  // allEntries eviction evict nothing here; `beforeInvocation: true` clears
  // whatever the outcome, as in Spring.
  void afterFailure(Object error) {
    for (final operation in _operations) {
      if (operation is CachePutOperation ||
          operation is CacheEvictOperation && !operation.beforeInvocation) {
        _evictAfterFailure(operation);
      }
    }
  }

  // The entry of [operation]'s key, evicted from its caches; nothing for
  // allEntries and for a key that reads `#result`, which a failed call does
  // not have. A condition reading `#result` passes, `unless` is not read;
  // the rest is decided as after a normal return (a false condition evicts
  // nothing). Nothing here replaces the method's error: an expression or a
  // resolver that fails, and an error the error handler throws again, are
  // logged with the cache's name and the type of the key, never the key.
  void _evictAfterFailure(CacheOperation operation) {
    if ((operation is CacheEvictOperation && operation.cacheWide) ||
        (operation.key?.contains(_readsResult) ?? false)) {
      return;
    }
    try {
      if (!conditionBeforeInvocation(operation)) {
        return;
      }
      final caches = this.caches(operation);
      final key = this.key(operation);
      for (final cache in caches) {
        try {
          _evict(cache, key);
        } on Object catch (error, stackTrace) {
          _log.error(
            "Cache '${cache.name}' failed to evict the entry with a key of "
            'type ${key.runtimeType} after ${operation.name} failed',
            error: error,
            stackTrace: stackTrace,
          );
        }
      }
    } on Object catch (error, stackTrace) {
      _log.error(
        '${operation.description} evicted nothing after the method failed: '
        'its condition, key or caches could not be computed',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  // After the method returned [value] (or a hit was found): stores it for
  // the @Cacheable operations that [missed] and for @CachePut, then evicts.
  void afterInvocation(Object? value) {
    final result = _Result(value);
    for (final MapEntry(key: operation, value: key) in missed.entries) {
      if (!unless(operation, result)) {
        for (final cache in caches(operation)) {
          _put(cache, key, value);
        }
      }
    }
    for (final operation in _operations) {
      switch (operation) {
        case CachePutOperation()
            when condition(operation, result) && !unless(operation, result):
          final key = this.key(operation, result);
          for (final cache in caches(operation)) {
            _put(cache, key, value);
          }
        case CacheEvictOperation()
            when !operation.beforeInvocation && condition(operation, result):
          evict(operation, result);
        default:
          break;
      }
    }
  }

  // The value of the expression [text] of [operation], by its compiled
  // form [compiled] when there is one; when that throws, the interpreter's
  // value or error is the answer.
  Object? _evaluate(
    String text,
    CompiledExpressionFunction? compiled,
    CacheOperation operation,
    _Result? result,
  ) {
    final signature = _invocation.signature;
    final args = _invocation.args;
    final root = CacheExpressionRoot(
      method: signature,
      args: args,
      target: _invocation.target,
      caches: operation.cacheNames,
    );
    // Made once: for the properties of a value whose type the build did
    // not know (`principal.username`), and for the interpreter.
    StandardEvaluationContext? made;
    StandardEvaluationContext context() =>
        made ??= _context(root, signature, args, result);
    if (compiled != null && _interceptor._compiles) {
      try {
        return compiled(
          SpelInput(
            args,
            root: root,
            result: result?.value,
            target: root.target,
            beans: _interceptor.beanFactory,
            extensions: _interceptor.extensions,
            properties: SpelInput.readingThrough(context),
          ),
        );
      } on Object {
        // The interpreter's answer, below: its value or its error.
      }
    }
    return _interceptor._expression(text).getValue(context());
  }

  // What the interpreter evaluates an expression of the call in.
  StandardEvaluationContext _context(
    CacheExpressionRoot root,
    MethodSignature signature,
    List<Object?> args,
    _Result? result,
  ) {
    final context = StandardEvaluationContext(root)
      ..addPropertyAccessor(_rootAccessor)
      ..addPropertyAccessor(const _MethodSignatureAccessor())
      ..addPropertyAccessor(
        IntrospectionPropertyAccessor(_interceptor.introspector),
      )
      ..addMethodResolver(
        IntrospectionMethodResolver(_interceptor.introspector),
      );
    if (_interceptor.beanFactory case final factory?) {
      context.beanResolver = BeanFactoryResolver(factory);
    }
    applyEvaluationContextExtensions(
      context,
      _interceptor.extensions,
      rootNames: CacheExpressionRoot.names,
    );
    for (var i = 0; i < args.length; i++) {
      context
        ..setVariable('p$i', args[i])
        ..setVariable('a$i', args[i]);
      if (i < signature.parameterNames.length) {
        context.setVariable(signature.parameterNames[i], args[i]);
      }
    }
    if (result != null) {
      context.setVariable('result', result.value);
    }
    return context;
  }

  static final _rootAccessor = FunctionPropertyAccessor<CacheExpressionRoot>(
    getters: {
      'method': (root) => root.method,
      'methodName': (root) => root.methodName,
      'args': (root) => root.args,
      'target': (root) => root.target,
      'targetClass': (root) => root.targetClass,
      'caches': (root) => root.caches,
    },
  );
}

// `#root.method.name` and the other properties of the method, like
// Spring's `java.lang.reflect.Method` in the root object (read-only).
final class _MethodSignatureAccessor implements PropertyAccessor {
  const _MethodSignatureAccessor();

  static Object? _read(MethodSignature method, String name) => switch (name) {
    'name' => method.name,
    'declaringClass' || 'declaringType' => method.declaringType,
    'returnType' => method.returnType,
    'parameterTypes' => method.parameterTypes,
    'parameterNames' => method.parameterNames,
    'parameterCount' => method.parameterTypes.length,
    'annotations' => method.annotations,
    _ => _missing,
  };

  static final _missing = Object();

  @override
  bool canRead(EvaluationContext context, Object target, String name) =>
      target is MethodSignature && !identical(_read(target, name), _missing);

  @override
  Object? read(EvaluationContext context, Object target, String name) =>
      _read(target as MethodSignature, name);

  @override
  bool canWrite(EvaluationContext context, Object target, String name) => false;

  @override
  void write(
    EvaluationContext context,
    Object target,
    String name,
    Object? newValue,
  ) => throw UnsupportedError('The method of a cache call is read-only');
}

// A method result (wrapped, so `null` results differ from "no result").
final class _Result {
  _Result(this.value);

  final Object? value;
}
