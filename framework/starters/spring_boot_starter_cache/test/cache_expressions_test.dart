// The expressions of the cache operations: the compiled form of each (a
// function of a SpelInput) and the EvaluationContextExtension beans whose
// names they read. In code (a CacheOperationSource of the test's, an
// interceptor built by hand) and in an application started by
// springBootTest; test/declarative/ has the @SpringBootTest class.
import 'package:spring_boot_starter_cache/spring_auto_configuration.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'books.dart';
import 'support/tenant_shelf.dart';

// Gives the operation [find] for Books.find, and none for the others.
final class _FindSource implements CacheOperationSource {
  _FindSource(this.find);

  final CacheOperation find;

  @override
  List<CacheOperation> getCacheOperations(MethodSignature signature) => [
    if (signature.name == 'find') find,
  ];
}

// A parser under which every expression is interpreted: its operation
// limit is below the default one the build compiles for.
final _interpreting = SpelExpressionParser(
  SpelParserConfiguration.builder()
      .maximumOperations(SpelParserConfiguration.defaultMaxOperations - 1)
      .build(),
);

final class _Tenants extends EvaluationContextExtension {
  _Tenants(this.tenant);

  final String tenant;

  @override
  String get extensionId => 'tenants';

  @override
  Map<String, Object?> get properties => {
    'tenant': tenant,
    // Names of the root object: never read from an extension.
    'methodName': 'shadowed',
    'caches': const ['shadowed'],
  };

  @override
  Map<String, Object> get functions => {
    'tenantOf': (String isbn) => '$tenant/$isbn',
  };
}

void main() {
  late InMemoryCacheManager manager;

  Books proxy(
    CacheOperation find, {
    ExpressionParser? parser,
    List<EvaluationContextExtension> extensions = const [],
  }) => booksProxyFactory.createProxy(Books(), [
    DefaultPointcutAdvisor(
      const CacheAnnotationPointcut(),
      CacheInterceptor(
        cacheManager: manager,
        cacheOperationSource: _FindSource(find),
        parser: parser,
        extensions: extensions,
      ),
    ),
  ]) as Books;

  Iterable<Object?> keys() => [
    for (final key in ['1', 'compiled 1', 'acme:1', 'acme/1', 'find'])
      if (manager.getCache('books')!.get(key) != null) key,
  ];

  setUp(() => manager = InMemoryCacheManager());

  group('the compiled form of an expression', () {
    // Each compiled form below gives another key than its text, only to
    // show which of the two ran; a real one gives what its text gives.
    test('runs instead of the text', () {
      proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: '#isbn',
          compiledKey: (input) => 'compiled ${input.arguments[0]}',
        ),
      ).find('1');
      expect(keys(), ['compiled 1']);
    });

    test('is left out under a parser whose operation limit is lower than '
        'the default', () {
      proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: '#isbn',
          compiledKey: (input) => 'compiled ${input.arguments[0]}',
        ),
        parser: _interpreting,
      ).find('1');
      expect(keys(), ['1']);
    });

    test('that throws leaves the answer to the interpreter', () {
      proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: '#isbn',
          compiledKey: (_) => throw StateError('not this time'),
        ),
      ).find('1');
      expect(keys(), ['1']);
    });

    test("that throws, with a text that fails, gives the interpreter's "
        'error', () {
      final books = proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: '#isbn.noSuchProperty',
          compiledKey: (_) => throw StateError('not this time'),
        ),
      );
      expect(() => books.find('1'), throwsA(isA<SpelEvaluationException>()));
      expect(books.count('find'), 0);
    });

    test('reads the call from its SpelInput: the arguments, the root, the '
        'result, the target and the extensions', () {
      final inputs = <String, SpelInput>{};
      final tenants = _Tenants('acme');
      final target = Books();
      (booksProxyFactory.createProxy(target, [
        DefaultPointcutAdvisor(
          const CacheAnnotationPointcut(),
          CacheInterceptor(
            cacheManager: manager,
            extensions: [tenants],
            cacheOperationSource: _FindSource(
              CacheableOperation(
                name: 'Books.find',
                cacheNames: const ['books'],
                key: '#isbn',
                compiledKey: (input) => (inputs['key'] = input).arguments[0],
                condition: 'true',
                compiledCondition: (input) {
                  inputs['condition'] = input;
                  return true;
                },
                unless: 'false',
                compiledUnless: (input) {
                  inputs['unless'] = input;
                  return false;
                },
              ),
            ),
          ),
        ),
      ]) as Books).find('1');
      final key = inputs['key']!;
      final root = key.root! as CacheExpressionRoot;
      expect(key.arguments, ['1']);
      expect(root.methodName, 'find');
      expect(root.targetClass, 'Books');
      expect(root.caches, ['books']);
      expect(root.args, ['1']);
      expect(key.target, same(target));
      expect(root.target, same(target));
      expect(key.extensions, [tenants]);
      expect(key.extension('tenants'), same(tenants));
      expect(key.result, isNull);
      expect(inputs['condition']!.result, isNull);
      expect(inputs['unless']!.result, 'title of 1');
    });

    test('of a condition and of unless decide like their text', () {
      final books = proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: '#isbn',
          compiledKey: (input) => input.arguments[0],
          condition: "#isbn != '2'",
          compiledCondition: (input) => input.arguments[0] != '2',
          unless: "#result == 'title of 3'",
          compiledUnless: (input) => input.result == 'title of 3',
        ),
      );
      ['1', '1', '2', '2', '3', '3'].forEach(books.find);
      expect(books.count('find'), 5);
    });

    test('asking for an extension there is not fails, and the interpreter '
        'answers', () {
      final books = proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: "tenant + ':' + #isbn",
          compiledKey: (input) => input.extension('missing').properties,
        ),
        extensions: [_Tenants('acme')],
      )..find('1');
      expect(keys(), ['acme:1']);
      expect(books.count('find'), 1);
      expect(
        () => const SpelInput([]).extension('missing'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('"missing"'),
          ),
        ),
      );
    });
  });

  group('EvaluationContextExtension', () {
    test('a key reads the properties and the functions of the extensions', () {
      proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: "tenant + ':' + #isbn",
        ),
        extensions: [_Tenants('acme')],
      ).find('1');
      proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: 'tenantOf(#isbn)',
        ),
        extensions: [_Tenants('acme')],
      ).find('1');
      expect(keys(), ['acme:1', 'acme/1']);
    });

    test('its id reaches it alone', () {
      proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: "tenants.tenant + ':' + #isbn",
        ),
        extensions: [_Tenants('acme')],
      ).find('1');
      expect(keys(), ['acme:1']);
    });

    test('the names of the root are never read from an extension', () {
      proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: 'methodName',
        ),
        extensions: [_Tenants('acme')],
      ).find('1');
      expect(keys(), ['find']);
      proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: "caches[0] + ':' + #isbn",
        ),
        extensions: [_Tenants('acme')],
      ).find('2');
      expect(manager.getCache('books')!.get('books:2'), isNotNull);
    });

    test('without the extension, its name is an error of the call', () {
      final books = proxy(
        CacheableOperation(
          name: 'Books.find',
          cacheNames: const ['books'],
          key: "tenant + ':' + #isbn",
        ),
      );
      expect(() => books.find('1'), throwsA(isA<SpelEvaluationException>()));
    });
  });

  group('the application started by springBootTest', () {
    final app = springBootTest(
      SpringApplication(
        [shelfModule],
        autoConfigurations: [
          springBootAutoConfiguration,
          springBootStarterCacheAutoConfiguration,
        ],
      ),
      properties: {'spring.main.banner-mode': 'off'},
    );

    test('a key reads the name of an extension bean', () {
      final shelf = app.getBean<Shelf>()
        ..find('1')
        ..find('1');
      expect(shelf.loads, 1);
      expect(
        app.getBean<CacheManager>().getCache('books')!.get('acme:1')?.value,
        'book 1',
      );
    });

    test('the extensions are not made with the cache advice, so the beans '
        'they need are advised too', () {
      final shelf = app.getBean<Shelf>()
        ..find('2')
        ..find('3');
      expect(shelf.loads, greaterThanOrEqualTo(2));
      // Each key read `tenant`, which asked the directory: a cache hit
      // from the second time on.
      expect(app.getBean<Directory>().lookups, 1);
      expect(app.getBean<CacheInterceptor>().extensions, [
        isA<TenantExtension>(),
      ]);
    });
  });
}
