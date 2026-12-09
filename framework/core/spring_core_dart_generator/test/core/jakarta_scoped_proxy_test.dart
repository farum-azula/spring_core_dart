import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';

// JSR-330 Provider<T>, JSR-250 @Resource and scoped proxies.

const _scan = r'''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:pkg/spring_gen/src/beans.spring.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''';

const _header = "import 'package:spring_core_dart/spring_core_dart.dart';\n";

Future<TestBuilderResult> _build(
  Map<String, Object> sources, {
  ProxyMode proxyMode = ProxyMode.none,
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  return await testBuilder(
    SpringBuilder(generations: packageGenerations, proxyMode: proxyMode),
    {for (final MapEntry(:key, :value) in sources.entries) 'pkg|$key': value},
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
}

String _normalize(String code) => code
    .replaceAll(RegExp(r'\b_i\d+\.'), '')
    .replaceAll(RegExp(r'\s'), '')
    .replaceAllMapped(RegExp(r',([)\]}])'), (m) => m[1]!);

Matcher _has(String code) => contains(_normalize(code));

String _output(TestBuilderResult result, String path) =>
    _normalize(moduleText(result, AssetId('pkg', path)));

Future<String> _generate(String beans, {ProxyMode? proxyMode}) async {
  final result = await _build({
    'lib/src/beans.dart': _scan,
    'lib/src/service.dart': '$_header$beans',
  }, proxyMode: proxyMode ?? ProxyMode.none);
  expect(result.errors, isEmpty);
  return _output(result, 'lib/spring_gen/src/beans.spring.dart');
}

Future<String> _errors(Map<String, String> files) async {
  final result = await _build({
    'lib/src/beans.dart': _scan,
    for (final MapEntry(:key, :value) in files.entries) key: '$_header$value',
  });
  expect(result.succeeded, isFalse);
  return result.errors.join('\n');
}

Future<String> _error(String beans) => _errors({'lib/src/service.dart': beans});

/// The diagnostics of the generated library at `severities` (errors and
/// warnings by default), resolved with the real runtime.
Future<List<String>> _diagnostics(
  Map<String, String> files, {
  ProxyMode proxyMode = ProxyMode.all,
}) async {
  final sources = {
    'lib/src/beans.dart': _scan,
    for (final MapEntry(:key, :value) in files.entries) key: '$_header$value',
  };
  final result = await _build(sources, proxyMode: proxyMode);
  expect(result.errors, isEmpty);
  final output = moduleText(result);
  return await resolveSources<List<String>>(
    {
      for (final MapEntry(:key, :value) in sources.entries) 'pkg|$key': value,
      ...moduleSources(output),
    },
    (resolver) async {
      final library = await resolver.libraryFor(
        AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
      );
      final errors = await moduleErrors(library);
      return [
        if (errors case ErrorsResult(:final diagnostics))
          for (final d in diagnostics)
            if (d.severity != Severity.info)
              '${d.diagnosticCode.lowerCaseName}: ${d.message}',
      ];
    },
    rootPackage: 'pkg',
    resolverFor: 'pkg|lib/spring_gen/src/beans.spring.dart',
    readAllSourcesFromFilesystem: true,
  );
}

const _jakarta = "import 'package:spring_core_dart/jakarta.dart' as jakarta;\n";

const _greeters = '''
abstract interface class Greeter { String greet(); }

@Component()
class English implements Greeter {
  @override
  String greet() => 'hello';
}
''';

void main() {
  test('Provider<T> points get the lazy provider', () async {
    final code = await _generate('''
$_jakarta$_greeters
@Component()
class Clock {
  Clock(this.greeter);
  final jakarta.Provider<Greeter> greeter;

  @Autowired()
  late jakarta.Provider<English> english;
}
''');
    expect(code, _has("r.provider<Greeter>(name: r'greeter')"));
    expect(code, _has("Dependency.provider(Greeter, name: r'greeter')"));
    expect(code, _has("r.provider<English>(name: r'english')"));
  });

  test('@Resource fields and setters inject by name', () async {
    final code = await _generate('''
$_jakarta$_greeters
@Component()
class Reports {
  @jakarta.Resource()
  late Greeter english;

  @jakarta.Resource(name: 'english')
  Greeter? other;

  Greeter? _viaSetter;
  @jakarta.Resource()
  set viaSetter(Greeter greeter) => _viaSetter = greeter;
}
''');
    expect(
      code,
      _has(
        "bean.english = r.resource<Greeter>(r'english', fallbackToType: true)",
      ),
    );
    expect(code, _has("r.optionalResource<Greeter>(r'english')"));
    expect(
      code,
      _has(
        "bean.viaSetter = r.resource<Greeter>(r'viaSetter', fallbackToType: "
        'true)',
      ),
    );
    expect(
      code,
      _has("Dependency.resource(Greeter, r'english', fallbackToType: true)"),
    );
    expect(
      code,
      _has("Dependency.resource(Greeter, r'english', optional: true)"),
    );
  });

  test('@Resource is rejected where Spring rejects it', () async {
    expect(
      await _error('''
$_jakarta$_greeters
@Component()
class Reports {
  Reports(@jakarta.Resource() this.greeter);
  final Greeter greeter;
}
'''),
      contains('fields and setters only'),
    );
    expect(
      await _error('''
$_jakarta$_greeters
@Component()
class Reports {
  @jakarta.Resource()
  late List<Greeter> greeters;
}
'''),
      contains('one bean by name'),
    );
  });

  test('@Scope(proxyMode:) registers the lazy proxy as scoped proxy', () async {
    const source = '''
@Component()
@Scope('session', proxyMode: ScopedProxyMode.targetClass)
class Cart {
  final items = <String>[];
  int get size => items.length;
}

@Component()
class Shop {
  Shop(this.cart);
  final Cart cart;
}
''';
    final code = await _generate(source);
    expect(code, _has(r"scope: r'session', scopedProxy: _$CartLazy.new"));
    expect(code, _has(r'class _$CartLazy implements Cart'));
    expect(
      code,
      _has(
        '/// Reaches the current `Cart` on every call '
        '(`ScopedProxyMode.targetClass`).',
      ),
    );
    final alsoLazy = await _generate(
      source.replaceFirst('Shop(this.cart)', 'Shop(@Lazy() this.cart)'),
    );
    expect(alsoLazy, _has('/// Resolves `Cart` on every call (`@Lazy`'));
    expect(alsoLazy, contains('ScopedProxyMode.targetClass'));
    expect(
      await _diagnostics({'lib/src/service.dart': source}),
      isEmpty,
      reason: 'the generated code compiles against the runtime',
    );
    expect(
      await _error('''
@Component()
@Scope(ScopeType.singleton, proxyMode: ScopedProxyMode.interfaces)
class Cart {}
'''),
      contains('a singleton needs no scoped proxy'),
    );
  });

  group('@Scope(proxyMode: ScopedProxyMode.interfaces)', () {
    const cart = '''
abstract interface class Cart {
  void add(String item);
  int get size;
}
''';
    String screenCart(String modifiers, String mode) =>
        '''
$cart
@Component()
@Scope('session', proxyMode: ScopedProxyMode.$mode)
${modifiers}class ScreenCart implements Cart {
  final _items = <String>[];
  @override
  void add(String item) => _items.add(item);
  @override
  int get size => _items.length;
}

@Component()
class Shop {
  Shop(this.cart);
  final Cart cart;
}
''';

    for (final modifiers in ['final ', 'base ', '']) {
      final kind = modifiers.isEmpty
          ? 'a class with private members'
          : 'a ${modifiers.trim()} class';
      test('$kind: the proxy implements its interfaces only, and the bean '
          'is registered under them', () async {
        final source = screenCart(modifiers, 'interfaces');
        final code = await _generate(source);
        expect(
          code,
          _has(
            "types: const [Cart], scope: r'session', "
            r'scopedProxy: _$ScreenCartScopedInterfaces.new',
          ),
        );
        expect(
          code,
          _has(r'class _$ScreenCartScopedInterfaces implements Cart'),
        );
        expect(code, _has('final Object Function() _resolve;'));
        expect(code, _has('(this._resolve() as Cart).add(item)'));
        expect(code, _has('(this._resolve() as Cart).size'));
        expect(
          await _diagnostics({'lib/src/service.dart': source}),
          isEmpty,
          reason: 'the generated code compiles against the runtime',
        );
      });

      test('$kind with targetClass fails the build, naming interfaces and '
          'the interface to inject', () async {
        expect(
          await _error(screenCart(modifiers, 'targetClass')),
          allOf(
            contains('proxyMode: ScopedProxyMode.interfaces'),
            contains('inject it by Cart'),
          ),
        );
      });
    }

    test(
      'several interfaces, one generic and one inherited: each member '
      'reaches the instance through the interface that declares it',
      () async {
        const source = '''
abstract interface class Countable {
  int get size;
}

abstract interface class Store<T> implements Countable {
  void put(T value);
}

abstract interface class Clearable {
  void clear();
}

@Component()
@Scope('session', proxyMode: ScopedProxyMode.interfaces)
final class Names implements Store<String>, Clearable {
  final _names = <String>[];
  @override
  void put(String value) => _names.add(value);
  @override
  int get size => _names.length;
  @override
  void clear() => _names.clear();
}

@Component()
class Roster {
  Roster(this.names, this.clearable);
  final Store<String> names;
  final Clearable clearable;
}
''';
        final code = await _generate(source);
        expect(code, _has('(this._resolve() as Store<String>).put(value)'));
        expect(code, _has('(this._resolve() as Countable).size'));
        expect(code, _has('(this._resolve() as Clearable).clear()'));
        expect(
          await _diagnostics({'lib/src/service.dart': source}),
          isEmpty,
          reason: 'the generated code compiles against the runtime',
        );
      },
    );

    test('a class that declares no interface fails the build', () async {
      expect(
        await _error('''
@Component()
@Scope('session', proxyMode: ScopedProxyMode.interfaces)
final class Basket {
  final items = <String>[];
}
'''),
        allOf(
          contains('Basket declares no interface'),
          contains('ScopedProxyMode.targetClass'),
        ),
      );
    });

    test('a final class without an interface and targetClass: the build '
        'says to add an interface or use ObjectProvider', () async {
      expect(
        await _error('''
@Component()
@Scope('session', proxyMode: ScopedProxyMode.targetClass)
final class Basket {
  final items = <String>[];
}
'''),
        allOf(
          contains('Add an interface with its members'),
          contains('ObjectProvider<Basket>'),
        ),
      );
    });

    test('a @Bean method of a final class: registered under its '
        'interfaces, behind the same proxy', () async {
      const source =
          '''
$cart
final class ScreenCart implements Cart {
  final _items = <String>[];
  @override
  void add(String item) => _items.add(item);
  @override
  int get size => _items.length;
}

@Configuration()
class Carts {
  @Bean()
  @Scope('session', proxyMode: ScopedProxyMode.interfaces)
  ScreenCart screenCart() => ScreenCart();
}
''';
      final code = await _generate(source);
      expect(
        code,
        _has(
          "types: const [Cart], scope: r'session', "
          r'scopedProxy: _$ScreenCartScopedInterfaces.new',
        ),
      );
      expect(
        await _diagnostics({'lib/src/service.dart': source}),
        isEmpty,
      );
    });
  });

  test('Provider and @Resource generated code compiles', () async {
    expect(
      await _diagnostics({
        'lib/src/service.dart':
            '''
$_jakarta$_greeters
@Component()
class Reports {
  Reports(this.provider);
  final jakarta.Provider<Greeter> provider;

  @jakarta.Resource()
  late Greeter english;
}
''',
      }),
      isEmpty,
    );
  });
}
