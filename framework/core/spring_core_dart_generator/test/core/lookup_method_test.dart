// `@Lookup` methods: a bean class with lookup methods (abstract or not)
// is created as a generated subclass whose lookup methods return beans of
// the container; a subclass AOP proxy extends that subclass.
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';

const _scan = r'''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:pkg/spring_gen/src/beans.spring.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''';

const _main = '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''';

const _header = "import 'package:spring_core_dart/spring_core_dart.dart';\n";

Future<TestBuilderResult> _build(
  Map<String, Object> sources, {
  ProxyMode proxyMode = ProxyMode.all,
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
    moduleText(result, AssetId('pkg', path));

/// The generated module of a `@ComponentScan` of [beans].
Future<String> _generate(
  String beans, {
  ProxyMode proxyMode = ProxyMode.all,
}) async {
  final result = await _build({
    'lib/src/beans.dart': _scan,
    'lib/src/service.dart': '$_header$beans',
  }, proxyMode: proxyMode);
  expect(result.errors, isEmpty);
  return _normalize(_output(result, 'lib/spring_gen/src/beans.spring.dart'));
}

/// The build errors of a `@ComponentScan` of [beans].
Future<String> _errors(String beans) async {
  final result = await _build({
    'lib/src/beans.dart': _scan,
    'lib/src/service.dart': '$_header$beans',
  });
  expect(result.succeeded, isFalse);
  return result.errors.join('\n');
}

/// The analyzer errors of the generated library `output` built from
/// [files] (plus the scan root unless [app]): the code must compile.
Future<List<String>> _compileErrors(
  Map<String, String> files, {
  bool app = false,
}) async {
  final sources = {
    if (app) 'bin/main.dart': _main else 'lib/src/beans.dart': _scan,
    for (final MapEntry(:key, :value) in files.entries) key: '$_header$value',
  };
  final result = await _build(sources);
  expect(result.errors, isEmpty);
  final path = app
      ? 'bin/spring_gen/main.spring.dart'
      : 'lib/spring_gen/src/beans.spring.dart';
  final output = _output(result, path);
  return await resolveSources<List<String>>(
    {
      for (final MapEntry(:key, :value) in sources.entries) 'pkg|$key': value,
      ...moduleSources(output),
    },
    (resolver) async {
      final library = await resolver.libraryFor(AssetId('pkg', path));
      final errors = await moduleErrors(library);
      return [
        if (errors case ErrorsResult(:final diagnostics))
          for (final diagnostic in diagnostics)
            if (diagnostic.severity == Severity.error) diagnostic.message,
      ];
    },
    rootPackage: 'pkg',
    resolverFor: 'pkg|$path',
    readAllSourcesFromFilesystem: true,
  );
}

const _beans = r'''
@Component()
@Scope(ScopeType.prototype)
class Command {}

@Component()
class AuditLog {}

@Component()
abstract class CommandManager {
  @Lookup()
  Command createCommand();

  @Lookup('auditLog')
  AuditLog auditLog();

  @Lookup()
  AuditLog? optionalLog();

  @Lookup('auditLog')
  AuditLog? namedOptionalLog();

  String process() => '${createCommand()}';
}
''';

void main() {
  test('an abstract @Component class with @Lookup methods is a bean '
      'created as a generated subclass: by type and by name', () async {
    final output = await _generate(_beans, proxyMode: ProxyMode.none);
    expect(
      output,
      _has(r'class _$CommandManagerLookup extends CommandManager {'),
    );
    expect(
      output,
      _has(r'''
        _$CommandManagerLookup(this._$beanFactory);
        final BeanFactory _$beanFactory;
        @override
        Command createCommand() => this._$beanFactory.getBean<Command>();
        @override
        AuditLog auditLog() =>
            (this._$beanFactory.getBeanByName(r'auditLog') as AuditLog);
        @override
        AuditLog? optionalLog() => this._$beanFactory.findBean<AuditLog>();
        @override
        AuditLog? namedOptionalLog() =>
            NullBean.orNull<AuditLog>(this._$beanFactory.getBeanByName(r'auditLog'));
      '''),
    );
    expect(output, _has(r'create: (r) => _$CommandManagerLookup(r)'));
    expect(
      output,
      _has("BeanDefinition<CommandManager>(name: r'commandManager'"),
    );
    expect(await _compileErrors({'lib/src/service.dart': _beans}), isEmpty);
  });

  test('a concrete @Lookup method is overridden (its body never runs); '
      'constructor parameters are forwarded', () async {
    const beans = '''
@Component()
@Scope(ScopeType.prototype)
class Command {}

@Component()
class Clock {}

@Component()
class Dispatcher {
  Dispatcher(this.clock, {this.name = 'main'});

  final Clock clock;
  final String name;

  @Lookup()
  Command command() => throw StateError('never called');
}
''';
    final output = await _generate(beans, proxyMode: ProxyMode.none);
    expect(
      output,
      _has(r'''
        class _$DispatcherLookup extends Dispatcher {
          _$DispatcherLookup(this._$beanFactory, super.p0, {super.name});
      '''),
    );
    expect(output, _has(r'create: (r) => _$DispatcherLookup(r,'));
    expect(await _compileErrors({'lib/src/service.dart': beans}), isEmpty);
  });

  test('lookup methods declared by a superclass, through a named '
      'constructor of a generic class', () async {
    const beans = '''
@Component()
@Scope(ScopeType.prototype)
class Command {}

abstract class Base<T extends Object> {
  @Lookup()
  T next();
}

@Component()
abstract base class Runner extends Base<Command> {
  Runner.create();
}
''';
    final output = await _generate(beans, proxyMode: ProxyMode.none);
    expect(
      output,
      _has(r'''
        final class _$RunnerLookup extends Runner {
          _$RunnerLookup(this._$beanFactory) : super.create();
      '''),
    );
    expect(
      output,
      _has(r'Command next() => this._$beanFactory.getBean<Command>();'),
    );
    expect(await _compileErrors({'lib/src/service.dart': beans}), isEmpty);
  });

  test('an abstract getter and an abstract final field are overridden as '
      'getters: by type, by name, nullable, inherited, from a mixin', () async {
    const beans = '''
@Component()
@Scope(ScopeType.prototype)
class Command {}

@Component()
class AuditLog {}

abstract class Base {
  @Lookup('auditLog')
  abstract final AuditLog inheritedLog;
}

mixin Source {
  @Lookup()
  abstract final Command mixedCommand;
}

@Component()
abstract class Manager extends Base with Source {
  @Lookup()
  Command get command;

  @Lookup()
  abstract final Command commandField;

  @Lookup('auditLog')
  AuditLog get auditLog;

  @Lookup()
  AuditLog? get optionalLog;

  @Lookup()
  Command get concrete => throw StateError('never read');
}
''';
    final output = await _generate(beans, proxyMode: ProxyMode.none);
    expect(
      output,
      _has(r'''
        @override
        Command get command => this._$beanFactory.getBean<Command>();
        @override
        Command get commandField => this._$beanFactory.getBean<Command>();
        @override
        AuditLog get auditLog =>
            (this._$beanFactory.getBeanByName(r'auditLog') as AuditLog);
        @override
        AuditLog? get optionalLog => this._$beanFactory.findBean<AuditLog>();
        @override
        Command get concrete => this._$beanFactory.getBean<Command>();
      '''),
    );
    expect(
      output,
      _has(r'''
        AuditLog get inheritedLog =>
            (this._$beanFactory.getBeanByName(r'auditLog') as AuditLog);
      '''),
    );
    expect(
      output,
      _has(
        r'Command get mixedCommand => this._$beanFactory.getBean<Command>();',
      ),
    );
    expect(await _compileErrors({'lib/src/service.dart': beans}), isEmpty);
  });

  test('a getter declared by a generic superclass is overridden with the '
      'type argument', () async {
    const beans = '''
@Component()
@Scope(ScopeType.prototype)
class Command {}

abstract class Base<T extends Object> {
  @Lookup()
  T get next;

  @Lookup()
  abstract final T? maybe;
}

@Component()
abstract class Runner extends Base<Command> {}
''';
    final output = await _generate(beans, proxyMode: ProxyMode.none);
    expect(
      output,
      _has(r'''
        @override
        Command get next => this._$beanFactory.getBean<Command>();
        @override
        Command? get maybe => this._$beanFactory.findBean<Command>();
      '''),
    );
    expect(await _compileErrors({'lib/src/service.dart': beans}), isEmpty);
  });

  group('lookup on an advised bean', () {
    test('a wrapper proxy forwards to the lookup subclass', () async {
      final output = await _generate(_beans);
      expect(
        output,
        _has(
          r'class _$CommandManagerProxy with AdvisedWrapper '
          'implements CommandManager',
        ),
      );
      expect(output, _has(r'create: (r) => _$CommandManagerLookup(r)'));
      expect(await _compileErrors({'lib/src/service.dart': _beans}), isEmpty);
    });

    test('a subclass proxy extends the lookup subclass', () async {
      const beans = '''
@Component()
@Scope(ScopeType.prototype)
class Command {}

@Component()
abstract class Counter {
  Counter(this.step);

  final int step;
  int _n = 0;

  int next() => _n += step;

  @Lookup()
  Command command();
}

@Configuration(proxyBeanMethods: false)
class Steps {
  @Bean()
  int step() => 2;
}
''';
      final output = await _generate(beans);
      expect(
        output,
        _has(r'''
          class _$CounterProxy extends _$CounterLookup with AdvisedSubclass {
            _$CounterProxy(super.p0, super.p1);
        '''),
      );
      expect(output, _has(r'create: (r) => _$CounterProxy(r,'));
      expect(output, _has('AopProxyFactory.subclass('));
      expect(await _compileErrors({'lib/src/service.dart': beans}), isEmpty);
    });
    test('getters and fields behind a wrapper proxy and a subclass proxy '
        'compile', () async {
      const beans = '''
@Component()
@Scope(ScopeType.prototype)
class Command {}

@Component()
class AuditLog {}

@Aspect()
@Component()
class Counting {
  @Around('execution(* *.run(..))')
  Object? around(ProceedingJoinPoint join) => join.proceed();
}

@Component()
abstract class Wrapped {
  @Lookup()
  Command get command;

  @Lookup('auditLog')
  abstract final AuditLog log;

  int run() => 1;
}

@Component()
abstract class Subclassed {
  Subclassed(this.step);

  final int step;
  int _n = 0;

  @Lookup()
  Command get command;

  @Lookup('auditLog')
  abstract final AuditLog log;

  int run() => _n += step;
}

@Configuration(proxyBeanMethods: false)
class Steps {
  @Bean()
  int step() => 2;
}
''';
      final output = await _generate(beans);
      expect(
        output,
        _has(
          r'class _$WrappedProxy with AdvisedWrapper implements Wrapped',
        ),
      );
      expect(
        output,
        _has(r'class _$SubclassedProxy extends _$SubclassedLookup'),
      );
      expect(output, _has(r'Command get command => this._$beanFactory'));
      expect(await _compileErrors({'lib/src/service.dart': beans}), isEmpty);
    });
  });

  test(
    'an abstract class without @Lookup methods is no bean: a stereotype on '
    'it fails the build, one without stays a plain base',
    () async {
      expect(
        await _errors('@Component() abstract class Base { void run(); }'),
        contains('@Component on the abstract class Base'),
      );
      final output = await _generate(
        'abstract class Base { void run(); }',
        proxyMode: ProxyMode.none,
      );
      expect(output, isNot(contains('Base')));
    },
  );

  group('build errors', () {
    Future<void> expectError(String beans, String message) async =>
        expect(await _errors(beans), contains(message));

    test(
      'a lookup method with parameters',
      () => expectError('''
@Component() class Command {}
@Component()
abstract class Manager {
  @Lookup()
  Command create(String name);
}
''', '@Lookup method Manager.create must not take parameters'),
    );

    test('a private, static or generic lookup method', () async {
      await expectError('''
@Component() class Command {}
@Component()
abstract class Manager {
  @Lookup()
  Command _create();
  void run() => _create();
}
''', '@Lookup method Manager._create must be public');
      await expectError('''
@Component() class Command {}
@Component()
class Manager {
  @Lookup()
  static Command create() => Command();
}
''', '@Lookup method Manager.create must not be static');
      await expectError('''
@Component()
abstract class Manager {
  @Lookup()
  T create<T>();
}
''', '@Lookup method Manager.create must not be generic');
    });

    test('a setter, a field with storage, a late, non-final, static or '
        'private member: every error in one report', () async {
      final errors = await _errors('''
@Component() class Command {}
@Component()
abstract class Manager {
  @Lookup()
  Command get command;
  @Lookup()
  set command(Command value);
  @Lookup()
  final Command stored = Command();
  @Lookup()
  abstract Command writable;
  @Lookup()
  late final Command deferred;
  @Lookup()
  late final Command deferredWithInitializer = Command();
  @Lookup()
  static Command get shared => Command();
  @Lookup()
  Command get _hidden;
  void run() => _hidden;
}
''');
      expect(
        errors,
        contains('@Lookup on the setter Manager.command: a lookup member'),
      );
      expect(errors, contains('@Lookup field Manager.stored has storage'));
      expect(errors, contains('@Lookup field Manager.writable must be final'));
      expect(errors, contains('abstract final'));
      expect(errors, contains('@Lookup field Manager.deferred is a late'));
      expect(
        errors,
        contains('@Lookup field Manager.deferredWithInitializer is a late'),
      );
      expect(errors, contains('@Autowired() late final Command deferred;'));
      expect(
        errors,
        contains('@Lookup getter Manager.shared must not be static'),
      );
      expect(
        errors,
        contains('@Lookup getter Manager._hidden must be public'),
      );
    });

    test(
      'a getter that looks up by type needs a bean class',
      () => expectError('''
@Component()
abstract class Manager {
  @Lookup()
  Object get thing;
}
''', '@Lookup getter Manager.thing returns Object: a lookup by type'),
    );

    test('a getter in a full-mode @Configuration class', () async {
      expect(
        await _errors('''
class Command {}
@Configuration()
class Config {
  @Bean()
  Command command() => Command();
  @Lookup()
  Command get lookedUp => command();
  @Lookup()
  abstract final Command lookedUpField;
}
'''),
        contains('is a full-mode @Configuration class'),
      );
    });

    test('a getter in a @Configuration class without bean method proxies '
        'is overridden', () async {
      const beans = '''
@Component()
@Scope(ScopeType.prototype)
class Command {}

@Configuration(proxyBeanMethods: false)
abstract class Config {
  @Lookup()
  Command get command;

  @Bean()
  String label() => 'config';
}
''';
      final output = await _generate(beans, proxyMode: ProxyMode.none);
      expect(
        output,
        _has(r'Command get command => this._$beanFactory.getBean<Command>();'),
      );
      expect(await _compileErrors({'lib/src/service.dart': beans}), isEmpty);
    });

    test('a getter with a body is a lookup member like a concrete method, '
        'and the other abstract members still fail', () async {
      expect(
        await _errors('''
@Component() class Command {}
@Component()
abstract class Manager {
  @Lookup()
  Command get command => Command();
  int get other;
}
'''),
        contains('abstract member get other'),
      );
    });

    test('a lookup by type without a class return type', () async {
      await expectError('''
@Component()
abstract class Manager {
  @Lookup()
  Object create();
}
''', '@Lookup method Manager.create returns Object: a lookup by type');
      await expectError('''
@Component()
abstract class Manager {
  @Lookup()
  void Function() create();
}
''', 'a lookup by type needs the bean class as return type');
    });

    test('a class the generated library cannot extend', () async {
      await expectError(
        '''
@Component() class Command {}
@Component()
final class Manager {
  @Lookup()
  Command create() => Command();
}
''',
        'Manager has @Lookup methods, which a generated subclass overrides to '
            'return beans of the container, but it cannot be extended (it is '
            'final)',
      );
      await expectError('''
@Component() class Command {}
@Component()
abstract class Manager {
  factory Manager() => throw UnimplementedError();
  @Lookup()
  Command create();
}
''', 'is created through the factory constructor');
    });

    test(
      'a full-mode @Configuration class',
      () => expectError('''
class Command {}
@Configuration()
class Config {
  @Bean()
  Command command() => Command();
  @Lookup()
  Command create() => command();
}
''', 'is a full-mode @Configuration class'),
    );

    test(
      'several optional constructors',
      () => expectError('''
@Component() class Command {}
@Component()
abstract class Manager {
  @Autowired(required: false)
  Manager();
  @Autowired(required: false)
  Manager.other(Command command);
  @Lookup()
  Command create();
}
''', 'Manager is created as a generated subclass (@Lookup methods)'),
    );
  });
}
