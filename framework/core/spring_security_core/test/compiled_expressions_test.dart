// The differential test of the expressions the build compiles: every
// expression of test/differential runs compiled and interpreted on the same
// calls, and both must give the same value or the same error.
//
// The cache annotations go through two interceptors around the generated
// proxy class: one runs the compiled forms (through a CacheOperationSource
// that counts their answers), the other has a parser that leaves every
// expression to the interpreter (SpelParserConfiguration
// .allowsCompiledExpressions). The method security expressions go through
// MethodSecurityExpressionHandler.evaluateCall, with and without their
// compiled form, for several users.
import 'package:spring_boot_starter_cache/spring_auto_configuration.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_security_core/spring_auto_configuration.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:test/test.dart';

import 'differential/app.dart';
import 'differential/expressions.dart';

ApplicationContextRunner _runner() => const ApplicationContextRunner()
    .withUserConfiguration(differentialBeans)
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
    .withAutoConfiguration(springBootStarterCacheAutoConfiguration)
    .withAutoConfiguration(springSecurityCoreAutoConfiguration)
    .withPropertyValues(['logging.level.root=warn']);

AopProxyFactory _proxies(String bean) =>
    differentialBeans.definitions.firstWhere((d) => d.name == bean).aopProxy!;

// The calls of each cached method, in order: a repeated call reads what the
// first one stored.
final _keyCalls = <String, List<Object? Function(Keys keys)>>{
  'plain': [(k) => k.plain(1), (k) => k.plain(1), (k) => k.plain(-7)],
  'arithmetic': [
    (k) => k.arithmetic(5),
    (k) => k.arithmetic(-3),
    (k) => k.arithmetic(0),
  ],
  'mixed': [(k) => k.mixed(4, 3.5), (k) => k.mixed(-5, -1)],
  'large': [(k) => k.large(3), (k) => k.large(-3), (k) => k.large(9000000000)],
  'product': [(k) => k.product(3, 1.5), (k) => k.product(0, -2)],
  'compared': [
    (k) => k.compared(2, 2.5),
    (k) => k.compared(3, 3),
    (k) => k.compared(0, double.parse('-0')),
    (k) => k.compared(1, double.nan),
  ],
  'concatenated': [
    (k) => k.concatenated('ada', 1),
    (k) => k.concatenated('', -2),
  ],
  'rootMembers': [(k) => k.rootMembers(7)],
  'rootArguments': [(k) => k.rootArguments(8)],
  'targetMember': [(k) => k.targetMember(9)],
  'itemMembers': [
    (k) => k.itemMembers(Item('pen', 'ada', price: 1.5)),
    (k) => k.itemMembers(Item('ink', 'bob')),
  ],
  'nullSafe': [(k) => k.nullSafe(Item('pen', 'ada')), (k) => k.nullSafe(null)],
  'elvis': [(k) => k.elvis('ada'), (k) => k.elvis(null), (k) => k.elvis('')],
  'ternary': [(k) => k.ternary(11), (k) => k.ternary(-1), (k) => k.ternary(10)],
  'listIndex': [
    (k) => k.listIndex(['a', 'b', 'c']),
    (k) => k.listIndex(['a']),
  ],
  'mapIndex': [
    (k) => k.mapIndex({'a': 1}),
    (k) => k.mapIndex({'b': 2}),
  ],
  'stringMethods': [(k) => k.stringMethods('ada')],
  'substring': [(k) => k.substring('abcdef'), (k) => k.substring('ab')],
  'negated': [(k) => k.negated(4), (k) => k.negated(0)],
  'logic': [
    (k) => k.logic(true, 2),
    (k) => k.logic(false, 0),
    (k) => k.logic(true, 1),
  ],
  'ordered': [
    (k) => k.ordered('zed'),
    (k) => k.ordered('ada'),
    (k) => k.ordered('m'),
  ],
  'numberEquality': [(k) => k.numberEquality(1), (k) => k.numberEquality(2)],
  'positional': [(k) => k.positional(1, 2)],
  'divisionByZero': [(k) => k.divisionByZero(1)],
  'conditional': [
    (k) => k.conditional(3),
    (k) => k.conditional(4),
    (k) => k.conditional(4),
    (k) => k.conditional(100),
  ],
  'matching': [(k) => k.matching('abc'), (k) => k.matching('Abc')],
  'unlessNull': [
    (k) => k.unlessNull(1),
    (k) => k.unlessNull(2),
    (k) => k.unlessNull(2),
  ],
  'unlessLength': [(k) => k.unlessLength(2), (k) => k.unlessLength(5)],
  'put': [(k) => k.put(1), (k) => k.put(2), (k) => k.put(0)],
  'evict': [
    (k) {
      k.evict(2);
      return null;
    },
    (k) {
      k.evict(3);
      return null;
    },
  ],
};

// The compiled expressions that throw on every call above, so the
// interpreter answers each time (its error, the same either way).
const _alwaysInterpreted = {'Keys.divisionByZero #id / 0'};

// A call of a secured method: its arguments, what it returned (for
// @PostAuthorize) and the element being filtered (for the filters).
final class _GuardCall {
  const _GuardCall(this.arguments, {this.result, this.element});

  final List<Object?> arguments;
  final Object? result;
  final Object? element;

  @override
  String toString() => [
    'arguments ${_describe(arguments)}',
    if (result != null) 'result ${_describe(result)}',
    if (element != null) 'element ${_describe(element)}',
  ].join(', ');
}

final _guardCalls = <String, List<_GuardCall>>{
  'role': [const _GuardCall([])],
  'roleOrAuthority': [const _GuardCall([])],
  'authenticated': [const _GuardCall([])],
  'fully': [const _GuardCall([])],
  'owner': [
    const _GuardCall(['ada']),
    const _GuardCall(['bob']),
    const _GuardCall(['']),
  ],
  'ownerOrAdmin': [
    const _GuardCall(['ada']),
    const _GuardCall([null]),
  ],
  'amount': [
    const _GuardCall([2]),
    const _GuardCall([3]),
    const _GuardCall([100]),
    const _GuardCall([-4]),
  ],
  'ratio': [
    const _GuardCall([0.7, true]),
    const _GuardCall([0.5, true]),
    const _GuardCall([0.2, false]),
  ],
  'item': [
    _GuardCall([Item('a', 'ada', price: 10.5)]),
    _GuardCall([Item('b', 'ada', price: 11)]),
    _GuardCall([Item('c', 'bob')]),
  ],
  'nullableItem': [
    _GuardCall([Item('a', 'ada')]),
    const _GuardCall([null]),
  ],
  'matching': [const _GuardCall([])],
  'name': [
    const _GuardCall(['ada']),
    const _GuardCall(['al']),
    const _GuardCall(['bob']),
  ],
  'principalName': [
    const _GuardCall(['ada']),
    const _GuardCall(['bob']),
  ],
  'nullablePrincipalName': [
    const _GuardCall(['ada']),
    const _GuardCall([null]),
  ],
  'echo': [
    const _GuardCall(['ada'], result: 'ada'),
    const _GuardCall(['ada'], result: 'bob'),
  ],
  'find': [
    _GuardCall(['ada'], result: Item('book', 'ada')),
    _GuardCall(['bob'], result: Item('book', 'bob')),
  ],
  'maybe': [
    const _GuardCall(['abc'], result: 'abc'),
    const _GuardCall([null]),
    const _GuardCall(['ab'], result: 'ab'),
  ],
  'items': [
    _GuardCall([], element: Item('a', 'ada')),
    _GuardCall([], element: Item('b', 'bob')),
  ],
  'keep': [
    _GuardCall([<Item>[]], element: Item('a', 'ada', price: 2)),
    _GuardCall([<Item>[]], element: Item('b', 'bob', price: 1)),
  ],
};

Authentication _user(String name, List<String> authorities) {
  final user = User.withUsername(
    name,
  ).password(null).authorityNames(authorities).build();
  return UsernamePasswordAuthenticationToken.authenticated(
    user,
    null,
    user.authorities,
  );
}

final _users = <String, Authentication?>{
  'nobody': null,
  'ada (ROLE_USER)': _user('ada', ['ROLE_USER']),
  'bob (ROLE_ADMIN, SCOPE_read)': _user('bob', ['ROLE_ADMIN', 'SCOPE_read']),
  'abc (no authority)': _user('abc', ['NONE']),
  'dan (SCOPE_read)': _user('dan', ['SCOPE_read']),
  'eve (ROLE_ADMIN)': _user('eve', ['ROLE_ADMIN']),
  'anonymous': AnonymousAuthenticationToken(
    'key',
    'anonymousUser',
    AuthorityUtils.createAuthorityList(['ROLE_ANONYMOUS']),
  ),
  'carl (not authenticated)':
      UsernamePasswordAuthenticationToken.unauthenticated('carl', 'secret'),
};

// A value with the type of each scalar, so `1` and `1.0` and `'1'` differ.
String _describe(Object? value) => switch (value) {
  null => 'null',
  List() => '[${value.map(_describe).join(', ')}]',
  Map() => '{${value.entries.map(_describeEntry).join(', ')}}',
  _ => '${value.runtimeType}($value)',
};

String _describeEntry(MapEntry<Object?, Object?> entry) =>
    '${_describe(entry.key)}: ${_describe(entry.value)}';

String _outcome(Object? Function() body) {
  try {
    return _describe(body());
  } on Object catch (error) {
    return 'throws ${error.runtimeType}: $error';
  }
}

void main() {
  test('every cache expression gives the same keys, conditions and unless '
      'compiled and interpreted', () async {
    await _runner().runAsync((started) async {
      final context = started.context;
      final introspector = context.getBean<Introspector>();
      final proxies = _proxies('keys');
      final source = _CountingSource();
      final compiledCaches = _RecordingCacheManager();
      final interpretedCaches = _RecordingCacheManager();
      Keys proxy(CacheInterceptor interceptor) => proxies.createProxy(Keys(), [
        DefaultPointcutAdvisor(
          const CacheAnnotationPointcut(),
          interceptor,
        ),
      ]) as Keys;
      final compiled = proxy(
        CacheInterceptor(
          cacheManager: compiledCaches,
          beanFactory: context,
          introspector: introspector,
          cacheOperationSource: source,
          cachePostProcessors: const [],
        ),
      );
      final interpreted = proxy(
        CacheInterceptor(
          cacheManager: interpretedCaches,
          beanFactory: context,
          introspector: introspector,
          parser: SpelExpressionParser(
            SpelParserConfiguration.builder()
                .maximumOperations(
                  SpelParserConfiguration.defaultMaxOperations - 1,
                )
                .build(),
          ),
          cachePostProcessors: const [],
        ),
      );

      final expressions = {
        for (final signature in proxies.signatures)
          for (final expression in signature.expressions)
            'Keys.${signature.name} ${expression.expression}',
      };
      final cached = {
        for (final signature in proxies.signatures)
          if (signature.annotations.isNotEmpty) signature.name,
      };
      expect(_keyCalls.keys, unorderedEquals(cached));
      expect(expressions, hasLength(greaterThanOrEqualTo(34)));

      final differences = <String>[];
      for (final MapEntry(key: method, value: calls) in _keyCalls.entries) {
        // Each method starts with empty caches: its keys meet only its own.
        compiledCaches.reset();
        interpretedCaches.reset();
        for (final (index, call) in calls.indexed) {
          final compiledOutcome = _outcome(() => call(compiled));
          final compiledLog = compiledCaches.take();
          final interpretedOutcome = _outcome(() => call(interpreted));
          final interpretedLog = interpretedCaches.take();
          if (compiledOutcome != interpretedOutcome ||
              compiledLog.join('; ') != interpretedLog.join('; ')) {
            differences.add(
              '$method call $index: compiled $compiledOutcome '
              '$compiledLog, interpreted $interpretedOutcome '
              '$interpretedLog',
            );
          }
        }
      }
      expect(differences, isEmpty);
      // Each compiled form gave the answer at least once, so the calls
      // above compared it with the interpreter, not the interpreter with
      // itself.
      expect(
        expressions.difference(source.answered),
        unorderedEquals(_alwaysInterpreted),
      );
      expect(source.failed, containsAll(_alwaysInterpreted));
    });
  });

  test('every method security expression grants, denies and fails alike '
      'compiled and interpreted, for every user', () async {
    await _runner().runAsync((started) async {
      final context = started.context;
      final handler = context.getBean<MethodSecurityExpressionHandler>();
      final proxies = _proxies('guards');
      final target = Guards();
      final secured = {
        for (final signature in proxies.signatures)
          if (signature.annotations.isNotEmpty) signature.name,
      };
      expect(_guardCalls.keys, unorderedEquals(secured));

      final differences = <String>[];
      final answered = <String>{};
      var compared = 0;
      for (final signature in proxies.signatures) {
        for (final expression in signature.expressions) {
          final text = expression.expression;
          for (final call in _guardCalls[signature.name]!) {
            for (final MapEntry(key: who, value: user) in _users.entries) {
              MethodSecurityExpressionRoot root() =>
                  handler.createRoot(() => user, target: target)
                    ..returnObject = call.result
                    ..filterObject = call.element;
              String run(CompiledExpressionFunction? compiled) => _outcome(
                () => handler.evaluateCall(
                  text,
                  compiled,
                  root(),
                  signature,
                  call.arguments,
                ),
              );
              final compiledOutcome = run(expression.evaluate);
              final interpretedOutcome = run(null);
              compared++;
              if (compiledOutcome != interpretedOutcome) {
                differences.add(
                  "${signature.name} '$text' as $who with $call: compiled "
                  '$compiledOutcome, interpreted $interpretedOutcome',
                );
              }
              final direct = root();
              try {
                if (expression.evaluate(
                  SpelInput(
                    call.arguments,
                    root: direct,
                    result: direct.returnObject,
                    element: direct.filterObject,
                    target: target,
                    beans: context,
                    extensions: handler.extensions,
                    properties: SpelInput.readingThrough(
                      () => handler.createEvaluationContext(
                        direct,
                        signature,
                        call.arguments,
                      ),
                    ),
                  ),
                ) is bool) {
                  answered.add('${signature.name} $text');
                }
              } on Object {
                // The interpreter answered that call.
              }
            }
          }
        }
      }
      expect(differences, isEmpty);
      final expressions = {
        for (final signature in proxies.signatures)
          for (final expression in signature.expressions)
            '${signature.name} ${expression.expression}',
      };
      expect(expressions, hasLength(greaterThanOrEqualTo(14)));
      expect(expressions.difference(answered), isEmpty);
      expect(compared, greaterThan(150));
    });
  });

  test("a cache key reads the current user through Spring Security's "
      'extension, interpreted', () async {
    await _runner().runAsync((started) async {
      final context = started.context;
      final keys = context.getBean<UserKeys>();
      // The names are the extension's: the build compiled none of them.
      expect([
        for (final signature in _proxies('userKeys').signatures)
          ...signature.expressions,
      ], isEmpty);
      String as(String user, String Function() call) =>
          SecurityContextHolder.runWithContext(
            call,
            SecurityContextImpl(_users[user]),
          );
      const ada = 'ada (ROLE_USER)';
      const bob = 'bob (ROLE_ADMIN, SCOPE_read)';

      expect(as(ada, keys.mine), 'notes 1');
      expect(as(ada, keys.mine), 'notes 1');
      expect(as(bob, keys.mine), 'notes 2');
      expect(as(bob, keys.visible), 'visible 3');
      expect(as(ada, keys.visible), 'visible 4');
      expect(as('eve (ROLE_ADMIN)', keys.visible), 'visible 3');

      final caches = context.getBean<CacheManager>();
      expect(caches.getCache('notes')!.get('ada')?.value, 'notes 1');
      expect(caches.getCache('notes')!.get('bob')?.value, 'notes 2');
      expect(caches.getCache('visible')!.get('admin')?.value, 'visible 3');
      expect(caches.getCache('visible')!.get('ada')?.value, 'visible 4');
    });
  });
}

// Gives the operations of the annotations with each compiled form wrapped,
// so the test knows which of them answered a call themselves (the
// programmatic form of a CacheOperationSource with compiled expressions).
final class _CountingSource implements CacheOperationSource {
  final _annotations = AnnotationCacheOperationSource();

  // `Class.member expression` of the compiled forms that returned a value,
  // and of those that threw.
  final answered = <String>{};
  final failed = <String>{};

  @override
  List<CacheOperation> getCacheOperations(MethodSignature signature) => [
    for (final operation in _annotations.getCacheOperations(signature))
      _counted(operation),
  ];

  CompiledExpressionFunction? _count(
    CacheOperation operation,
    String? text,
    CompiledExpressionFunction? compiled,
  ) => switch (compiled) {
    null => null,
    final compiled => (input) {
      final name = '${operation.name} $text';
      try {
        final value = compiled(input);
        answered.add(name);
        return value;
      } on Object {
        failed.add(name);
        rethrow;
      }
    },
  };

  CacheOperation _counted(CacheOperation operation) => switch (operation) {
    CacheableOperation() => CacheableOperation(
      name: operation.name,
      cacheNames: operation.cacheNames,
      key: operation.key,
      keyGenerator: operation.keyGenerator,
      cacheManager: operation.cacheManager,
      cacheResolver: operation.cacheResolver,
      condition: operation.condition,
      compiledKey: _count(operation, operation.key, operation.compiledKey),
      compiledCondition: _count(
        operation,
        operation.condition,
        operation.compiledCondition,
      ),
      unless: operation.unless,
      compiledUnless: _count(
        operation,
        operation.unless,
        operation.compiledUnless,
      ),
      sync: operation.sync,
    ),
    CachePutOperation() => CachePutOperation(
      name: operation.name,
      cacheNames: operation.cacheNames,
      key: operation.key,
      keyGenerator: operation.keyGenerator,
      cacheManager: operation.cacheManager,
      cacheResolver: operation.cacheResolver,
      condition: operation.condition,
      compiledKey: _count(operation, operation.key, operation.compiledKey),
      compiledCondition: _count(
        operation,
        operation.condition,
        operation.compiledCondition,
      ),
      unless: operation.unless,
      compiledUnless: _count(
        operation,
        operation.unless,
        operation.compiledUnless,
      ),
    ),
    CacheEvictOperation() => CacheEvictOperation(
      name: operation.name,
      cacheNames: operation.cacheNames,
      key: operation.key,
      keyGenerator: operation.keyGenerator,
      cacheManager: operation.cacheManager,
      cacheResolver: operation.cacheResolver,
      condition: operation.condition,
      compiledKey: _count(operation, operation.key, operation.compiledKey),
      compiledCondition: _count(
        operation,
        operation.condition,
        operation.compiledCondition,
      ),
      cacheWide: operation.cacheWide,
      beforeInvocation: operation.beforeInvocation,
    ),
  };
}

// Caches that write down what the interceptor does with them.
final class _RecordingCacheManager implements CacheManager {
  final _caches = <String, _RecordingCache>{};
  final _log = <String>[];

  /// What the caches were asked since the last call, then forgets it.
  List<String> take() {
    final taken = [..._log];
    _log.clear();
    return taken;
  }

  /// Empties every cache and forgets what they were asked.
  void reset() {
    for (final cache in _caches.values) {
      cache.empty();
    }
    _log.clear();
  }

  @override
  Cache? getCache(String name) =>
      _caches[name] ??= _RecordingCache(name, InMemoryCache(name), _log);

  @override
  Iterable<String> get cacheNames => _caches.keys;
}

final class _RecordingCache implements Cache {
  _RecordingCache(this.name, this._cache, this._log);

  @override
  final String name;
  final Cache _cache;
  final List<String> _log;

  @override
  ValueWrapper? get(Object? key) {
    final entry = _cache.get(key);
    _log.add(
      'get ${_describe(key)}: '
      '${entry == null ? 'miss' : _describe(entry.value)}',
    );
    return entry;
  }

  @override
  void put(Object? key, Object? value) {
    _log.add('put ${_describe(key)} = ${_describe(value)}');
    _cache.put(key, value);
  }

  @override
  ValueWrapper? putIfAbsent(Object? key, Object? value) {
    _log.add('putIfAbsent ${_describe(key)} = ${_describe(value)}');
    return _cache.putIfAbsent(key, value);
  }

  @override
  void evict(Object? key) {
    _log.add('evict ${_describe(key)}');
    _cache.evict(key);
  }

  @override
  bool evictIfPresent(Object? key) {
    _log.add('evictIfPresent ${_describe(key)}');
    return _cache.evictIfPresent(key);
  }

  @override
  void clear() {
    _log.add('clear');
    _cache.clear();
  }

  /// Removes every entry without writing it down.
  void empty() => _cache.clear();

  @override
  bool invalidate() {
    _log.add('invalidate');
    return _cache.invalidate();
  }
}
