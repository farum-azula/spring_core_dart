// `@Log`: a logger per class, like Lombok's `@Slf4j`, in the
// `log.spring.dart` of the source root that declares the class: a class
// `<Class>Log` with the logger as a constant, and an extension with the
// getter of its instances. The outputs are compiled with the libraries
// that use them.
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/core/log/log_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/generated_app.dart';

const _core = "import 'package:spring_core_dart/spring_core_dart.dart';\n";

// How a library of lib/ imports the loggers of lib/.
const _logs = "import 'package:pkg/spring_gen/log.spring.dart';\n";

final _libLogs = AssetId('pkg', 'lib/spring_gen/log.spring.dart');
final _binLogs = AssetId('pkg', 'bin/spring_gen/log.spring.dart');

const _application = '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''';

LogBuilder _logBuilder({Future<String?> Function(AssetId)? existing}) =>
    LogBuilder(readExistingOutput: existing ?? (_) async => null);

/// Builds [sources] (paths below `pkg|`) with [builder] (a new log builder
/// by default), then, with [modules], the main builder. [logs] gets the
/// log records as `LEVEL: message`.
Future<TestBuilderResult> _build(
  Map<String, String> sources, {
  LogBuilder? builder,
  bool modules = false,
  List<String>? logs,
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  return await testBuilders(
    [
      builder ?? _logBuilder(),
      if (modules) SpringBuilder(generations: packageGenerations),
    ],
    {for (final MapEntry(:key, :value) in sources.entries) 'pkg|$key': value},
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
    onLog: (record) => logs?.add('${record.level.name}: ${record.message}'),
  );
}

/// The content of [output], which [result] wrote.
String _text(TestBuilderResult result, AssetId output) =>
    result.readerWriter.testing.readString(output);

/// [code] without whitespace and import prefixes.
String _normalize(String code) =>
    code.replaceAll(RegExp(r'\b_i\d+\.'), '').replaceAll(RegExp(r'\s'), '');

/// Matches a generated text holding [code], whitespace and prefixes aside.
Matcher _hasCode(String code) => _NormalizedContains(_normalize(code));

final class _NormalizedContains extends CustomMatcher {
  _NormalizedContains(String code)
    : super('code containing', 'code', contains(code));

  @override
  Object? featureValueOf(Object? actual) => _normalize(actual! as String);
}

/// Builds [sources], expects the build to succeed, and compiles every
/// library of the sources with the files the build wrote; returns the
/// result.
Future<TestBuilderResult> _compiles(
  Map<String, String> sources, {
  bool modules = false,
}) async {
  final result = await _build(sources, modules: modules);
  expect(result.errors, isEmpty);
  final files = {
    ...sources,
    for (final id in result.outputs) id.path: _text(result, id),
  };
  final errors = await resolveSources<List<String>>(
    {for (final MapEntry(:key, :value) in files.entries) 'pkg|$key': value},
    (resolver) async {
      final messages = <String>[];
      for (final path in files.keys) {
        final id = AssetId('pkg', path);
        if (!path.endsWith('.dart') || !await resolver.isLibrary(id)) {
          continue;
        }
        final library = await resolver.libraryFor(id);
        for (final fragment in library.fragments) {
          final result = await library.session.getErrors(
            fragment.source.fullName,
          );
          if (result case ErrorsResult(:final diagnostics)) {
            messages.addAll([
              for (final diagnostic in diagnostics)
                if (diagnostic.severity == Severity.error)
                  '${fragment.source.uri}: ${diagnostic.message}',
            ]);
          }
        }
      }
      return messages;
    },
    rootPackage: 'pkg',
    resolverFor: 'pkg|${sources.keys.first}',
    readAllSourcesFromFilesystem: true,
  );
  expect(
    errors,
    isEmpty,
    reason: [
      for (final id in result.outputs) '$id:\n${_text(result, id)}',
    ].join('\n'),
  );
  return result;
}

/// Builds [sources], expects the build to fail and returns its errors.
Future<String> _errors(Map<String, String> sources) async {
  final result = await _build(sources);
  expect(result.succeeded, isFalse);
  return result.errors.join('\n');
}

void main() {
  test('an application in bin/: a lib/ class has its logger in lib/, the '
      'module none', () async {
    final result = await _compiles({
      'bin/main.dart': _application,
      'lib/checkout.dart':
          '''
$_core$_logs
@Component()
@Log()
class Checkout {
  void pay() => log.info('paid');
}
''',
    }, modules: true);
    expect(result.outputs, contains(_libLogs));
    expect(result.outputs, isNot(contains(_binLogs)));
    expect(
      _text(result, _libLogs),
      allOf(
        _hasCode("""
abstract final class CheckoutLog {
  static const log = SpringLog(r'pkg.Checkout');
}"""),
        _hasCode(r'''
extension $CheckoutLog on Checkout {
  SpringLog get log => CheckoutLog.log;
}'''),
      ),
    );
    expect(
      _text(result, AssetId('pkg', 'bin/spring_gen/main.spring.dart')),
      isNot(contains('SpringLog')),
    );
  });

  test('a package without an entry point has the loggers of lib/', () async {
    final result = await _compiles({
      'lib/checkout.dart':
          '$_core$_logs\n@Log()\nclass Checkout {\n'
          "  void pay() => log.info('paid');\n}\n",
    });
    expect(result.outputs, [_libLogs]);
  });

  test('a class of bin/ has its logger in bin/, named <package>.<Class> '
      'as in lib/', () async {
    final result = await _compiles({
      'bin/commands.dart':
          '''
${_core}import 'spring_gen/log.spring.dart';

@Log()
class ImportCommand {
  void run() => log.info('importing');
}
''',
      'bin/main.dart':
          "import 'commands.dart';\n\n"
          'void main() => ImportCommand().run();\n',
    });
    expect(result.outputs, [_binLogs]);
    expect(
      _text(result, _binLogs),
      allOf(
        contains("import '../commands.dart'"),
        _hasCode("static const log = SpringLog(r'pkg.ImportCommand');"),
      ),
    );
  });

  test('static code uses CheckoutLog.log; a library that uses the name '
      'declares nothing', () async {
    await _compiles({
      'lib/checkout.dart':
          '''
$_core$_logs
@Log()
class Checkout {
  static void audit() => CheckoutLog.log.info('audited');

  void pay() => log.info('paid');
}
''',
      'lib/audit.dart':
          '''
import 'package:pkg/checkout.dart';
$_logs
final auditLog = CheckoutLog.log;

void audit() => Checkout().log.info('audited');
''',
    });
  });

  test('the instances and static code share one logger', () async {
    final result = await runGeneratedApp(
      {
        'lib/checkout.dart':
            '''
$_core
@Log()
class Checkout {}

@Log(fieldName: 'logger')
class Repo<T> {}
''',
        'bin/main.dart': r'''
import 'dart:convert';

import 'package:pkg/checkout.dart';
import 'package:pkg/spring_gen/log.spring.dart';

void main() {
  print('RESULT ${jsonEncode([
    identical(Checkout().log, CheckoutLog.log),
    identical(Repo<int>().logger, RepoLog.logger),
    CheckoutLog.log.name,
    RepoLog.logger.name,
  ])}');
}
''',
      },
      builders: [_logBuilder()],
    );
    expect(result, [true, true, 'pkg.Checkout', 'pkg.Repo']);
  }, tags: ['integration']);

  test('fieldName names both the constant and the getter', () async {
    final result = await _compiles({
      'lib/payments.dart':
          '''
$_core$_logs
@Log(topic: 'shop.payments', fieldName: 'logger')
class Payments {
  static void audit() => PaymentsLog.logger.info('audited');

  void refund() => logger.warning('refund');
}
''',
    });
    expect(
      _text(result, _libLogs),
      allOf(
        _hasCode("""
abstract final class PaymentsLog {
  static const logger = SpringLog(r'shop.payments');
}"""),
        _hasCode(r'''
extension $PaymentsLog on Payments {
  SpringLog get logger => PaymentsLog.logger;
}'''),
      ),
    );
  });

  test('a generic class: the extension is on the raw type, its '
      'subclasses use it too', () async {
    final result = await _compiles({
      'lib/repo.dart':
          '''
$_core$_logs
@Log()
class Repo<T extends Object> {
  void save(T value) => log.debug(() => 'saving \$value');
}

class BookRepo extends Repo<String> {
  void clear() => log.info('cleared');
}
''',
    });
    expect(_text(result, _libLogs), _hasCode(r'extension $RepoLog on Repo {'));
  });

  test('a class declared in a part: its library is imported', () async {
    final result = await _compiles({
      'lib/shop.dart':
          "$_core$_logs\npart 'src/checkout.dart';\npart 'src/ledger.dart';\n",
      'lib/src/checkout.dart':
          "part of '../shop.dart';\n\n@Log()\nclass Checkout {\n"
          "  void pay() => log.info('paid');\n}\n",
      'lib/src/ledger.dart':
          "part of '../shop.dart';\n\nclass Ledger {\n"
          "  void post() => CheckoutLog.log.info('posted');\n}\n",
      // A part that names its library.
      'lib/journal.dart':
          "library shop.journal;\n\n$_core$_logs\npart 'journal_entry.dart';\n",
      'lib/journal_entry.dart':
          'part of shop.journal;\n\n@Log()\nclass Journal {\n'
          "  void write() => log.info('written');\n}\n",
    });
    expect(
      _text(result, _libLogs),
      allOf(
        contains("import 'package:pkg/shop.dart'"),
        contains("import 'package:pkg/journal.dart'"),
        _hasCode(r'extension $CheckoutLog on Checkout {'),
        _hasCode(r'extension $JournalLog on Journal {'),
      ),
    );
  });

  test('two classes of one name in two roots have a logger each', () async {
    final result = await _compiles({
      'lib/checkout.dart':
          '$_core$_logs\n@Log()\nclass Checkout {\n'
          "  void pay() => log.info('paid');\n}\n",
      'bin/checkout.dart':
          "${_core}import 'spring_gen/log.spring.dart';\n\n@Log()\n"
          "class Checkout {\n  void run() => log.info('run');\n}\n",
    });
    expect(result.outputs, unorderedEquals([_libLogs, _binLogs]));
    expect(
      _text(result, _binLogs),
      _hasCode("static const log = SpringLog(r'pkg.Checkout');"),
    );
  });

  test('two classes of one name in one root fail the build', () async {
    final errors = await _errors({
      'lib/orders/checkout.dart': '$_core\n@Log()\nclass Checkout {}\n',
      'lib/shop/checkout.dart': '$_core\n@Log()\nclass Checkout {}\n',
    });
    expect(
      errors,
      contains(
        '@Log on Checkout: lib/orders/checkout.dart declares a @Log class '
        'Checkout too',
      ),
    );
  });

  test('a library log.dart right in a root is no module: a plain one builds '
      'beside the loggers', () async {
    final result = await _compiles({
      'lib/log.dart': "${_core}const log = SpringLog('pkg');\n",
      'lib/checkout.dart':
          '$_core$_logs\n@Log()\nclass Checkout {\n'
          "  void pay() => log.info('paid');\n}\n",
    });
    expect(result.outputs, [_libLogs]);
  });

  test('a library log.dart right in a root that is a module fails the '
      'build: its module would be the file of the loggers', () async {
    final errors = await _errors({
      'lib/log.dart': '$_core\n@ComponentScan()\nconst Object scan = 0;\n',
      'bin/log.dart':
          "import 'package:spring_boot_dart/spring_boot_dart.dart';\n\n"
          '@SpringBootApplication()\nvoid main() {}\n',
    });
    expect(errors, contains('2 problems in this build'));
    expect(
      errors,
      contains(
        'lib/log.dart has a @ComponentScan, whose module would be '
        'lib/spring_gen/log.spring.dart, the file that holds the loggers of '
        'the @Log classes of lib/, so it gets none; rename lib/log.dart.',
      ),
    );
    expect(
      errors,
      contains(
        'bin/log.dart has a @SpringBootApplication, whose module would be '
        'bin/spring_gen/log.spring.dart',
      ),
    );
  });

  test('a logger that cannot work fails the build, every problem in one '
      'report', () async {
    final errors = await _errors({
      'lib/hidden.dart':
          '$_core\n@Log()\nclass _Hidden {}\n\nvoid use() => _Hidden();\n',
      'lib/a.dart': "$_core\n@Log(fieldName: 'class')\nclass A {}\n",
      'lib/b.dart': "$_core\n@Log(fieldName: '1log')\nclass B {}\n",
      'lib/c.dart': '$_core\n@Log()\nclass C {\n  final log = 1;\n}\n',
      'lib/d.dart':
          '$_core\nclass Base {\n  void log() {}\n}\n\n'
          '@Log()\nclass D extends Base {}\n',
      'lib/e.dart': "$_core\n@Log(fieldName: 'ELog')\nclass E {}\n",
      'lib/checkout.dart': '$_core\n@Log()\nclass Checkout {}\n',
      'lib/checkout_log.dart': 'class CheckoutLog {}\n',
      'lib/payments.dart': '$_core\n@Log()\nclass Payments {}\n',
      'test/fakes.dart': 'typedef PaymentsLog = Object;\n',
    });
    expect(errors, contains('8 problems in this build'));
    for (final message in [
      '@Log on A: fieldName "class" is not a valid getter name',
      '@Log on B: fieldName "1log" is not a valid getter name',
      '@Log on C: C already has a member "log"',
      '@Log on D: D already has a member "log"',
      '@Log on Payments: test/fakes.dart declares PaymentsLog',
    ]) {
      expect(errors, contains(message));
    }
    expect(
      errors,
      contains(
        '@Log on _Hidden: the class is private, so '
        'lib/spring_gen/log.spring.dart, which holds its logger, cannot '
        'name it',
      ),
    );
    expect(
      errors,
      contains(
        '@Log on E: fieldName "ELog" is the name of a declaration that '
        'lib/spring_gen/log.spring.dart writes for E',
      ),
    );
    expect(
      errors,
      contains(
        '@Log on Checkout: lib/checkout_log.dart declares CheckoutLog, the '
        'name of the class that holds the logger of Checkout in '
        'lib/spring_gen/log.spring.dart (CheckoutLog.log), so a library '
        "that imports 'package:pkg/spring_gen/log.spring.dart' and that "
        'file could not tell them apart',
      ),
    );
  });

  test('a class whose <Class>Log is a type of spring_core_dart fails the '
      'build, whatever its fieldName: SpringLog for a class Spring', () async {
    final errors = await _errors({
      'lib/spring.dart': "$_core\n@Log(fieldName: 'logger')\nclass Spring {}\n",
    });
    expect(
      errors,
      contains(
        '@Log on Spring: lib/spring_gen/log.spring.dart would hold its '
        'logger in a class SpringLog, and spring_core_dart exports a type '
        'SpringLog, so a library that imports '
        "'package:pkg/spring_gen/log.spring.dart' could not tell them apart; "
        'rename Spring (fieldName renames the getter and the constant, not '
        'the class SpringLog), or declare the logger yourself: '
        "const log = SpringLog('pkg.Spring');",
      ),
    );
  });

  test('@Log on a mixin, an enum, an extension or an extension type fails '
      'the build in every root, scanned or not, every problem in one '
      'report', () async {
    final errors = await _errors({
      'lib/audited.dart': '$_core\n@Log()\nmixin Audited {}\n',
      'lib/color.dart': '$_core\n@Log()\nenum Color { red }\n',
      'bin/id.dart': '$_core\n@Log()\nextension type Id(int value) {}\n',
      'test/parsing.dart':
          "$_core\n@Log(topic: 'pkg.parsing')\n"
          'extension Parsing on String {}\n',
      'example/counting.dart': '$_core\n@Log()\nextension on int {}\n',
    });
    expect(errors, contains('5 problems in this build'));
    expect(
      errors,
      contains(
        '@Log on mixin Audited: @Log takes a class (public, bean or not), not '
        'a mixin; put it on the classes that mix Audited in, or declare the '
        "logger yourself: const log = SpringLog('pkg.Audited');",
      ),
    );
    expect(
      errors,
      contains(
        '@Log on enum Color: @Log takes a class (public, bean or not), not an '
        'enum; declare the logger yourself: '
        "const log = SpringLog('pkg.Color');",
      ),
    );
    expect(
      errors,
      contains(
        '@Log on extension type Id: @Log takes a class (public, bean or not), '
        'not an extension type; declare the logger yourself: '
        "const log = SpringLog('pkg.Id');",
      ),
    );
    expect(
      errors,
      contains(
        '@Log on extension Parsing: @Log takes a class (public, bean or not), '
        'not an extension; declare the logger yourself: '
        "const log = SpringLog('pkg.parsing');",
      ),
    );
    expect(
      errors,
      contains(
        '@Log on the extension on int: @Log takes a class (public, bean or '
        'not), not an extension; declare the logger yourself: '
        "const log = SpringLog('pkg');",
      ),
    );
  });

  test('@Log on a mixin that a scan reaches is reported once, by the '
      "loggers' builder", () async {
    final result = await _build({
      'bin/main.dart': _application,
      'lib/audited.dart': '$_core\n@Log()\nmixin Audited {}\n',
    }, modules: true);
    expect(result.succeeded, isFalse);
    expect(
      '@Log on mixin Audited'.allMatches(result.errors.join('\n')),
      hasLength(1),
    );
  });

  test('a topic with line breaks stays inside the doc comment', () async {
    final result = await _compiles({
      'lib/payments.dart':
          '$_core\n'
          r"@Log(topic: 'neon\nvoid broken() {}\r\t\u0007')"
          '\nclass Payments {}\n',
    });
    final text = _text(result, _libLogs);
    // The formatter wraps the comment after `for`.
    expect(
      text,
      contains(
        r"/// `@Log` of [Payments]: the logger 'neon\nvoid broken() "
        r"{}\r\t\u{7}', for"
        '\n',
      ),
    );
    expect(text, isNot(contains('\nvoid broken()')));
  });

  test('only files with Log( outside comments are resolved', () {
    expect(LogBuilder.mentionsLog('@Log()\nclass A {}'), isTrue);
    expect(
      LogBuilder.mentionsLog("@spring.Log(topic: 'a')\nclass A {}"),
      isTrue,
    );
    expect(LogBuilder.mentionsLog('@Component() @Log()\nclass A {}'), isTrue);
    expect(LogBuilder.mentionsLog('/// @Log()\nclass A {}'), isFalse);
    expect(LogBuilder.mentionsLog("const log = SpringLog('a');"), isFalse);
  });

  group('the file of a former build', () {
    const good = '$_core\n@Log()\nclass Checkout {}\n';
    // Does not parse.
    const syntaxError = '$_core\n@Log()\nclass Checkout {\n';
    // Parses; a private class is an error of the builder.
    const validationError = '$_core\n@Log()\nclass _Checkout {}\n';
    const bin = '$_core\n@Log()\nclass ImportCommand {}\n';

    test('is kept while the sources do not parse, with one warning', () async {
      final builder = _logBuilder();
      final first = await _build({'lib/checkout.dart': good}, builder: builder);
      final content = _text(first, _libLogs);
      var logs = <String>[];
      var result = await _build(
        {'lib/checkout.dart': syntaxError},
        builder: builder,
        logs: logs,
      );
      expect(result.succeeded, isTrue);
      expect(_text(result, _libLogs), content);
      expect(logs.where((log) => log.startsWith('WARNING: ')), [
        allOf(
          contains('lib/spring_gen/log.spring.dart is kept unchanged'),
          contains('lib/checkout.dart has syntax errors'),
        ),
      ]);
      logs = [];
      result = await _build(
        {'lib/checkout.dart': '$syntaxError  void f('},
        builder: builder,
        logs: logs,
      );
      expect(_text(result, _libLogs), content);
      expect(logs.where((log) => log.startsWith('WARNING: ')), isEmpty);
    });

    test('is kept on a validation error, which fails the build; the other '
        'roots are written', () async {
      final builder = _logBuilder();
      final first = await _build({'lib/checkout.dart': good}, builder: builder);
      final content = _text(first, _libLogs);
      final result = await _build({
        'lib/checkout.dart': validationError,
        'bin/commands.dart': bin,
      }, builder: builder);
      expect(result.succeeded, isFalse);
      expect(
        result.errors.join('\n'),
        allOf(
          contains(
            'lib/spring_gen/log.spring.dart is kept unchanged until this '
            'error is fixed',
          ),
          contains('@Log on _Checkout: the class is private'),
        ),
      );
      expect(_text(result, _libLogs), content);
      expect(_text(result, _binLogs), contains('ImportCommandLog'));
    });

    test('is read from disk after a fresh start', () async {
      const onDisk = '// a former build\n';
      final result = await _build(
        {'lib/checkout.dart': syntaxError},
        builder: _logBuilder(
          existing: (id) async => id == _libLogs ? onDisk : null,
        ),
      );
      expect(result.succeeded, isTrue);
      expect(_text(result, _libLogs), onDisk);
    });

    test('without a file to keep, an error fails the build', () async {
      for (final source in [syntaxError, validationError]) {
        final result = await _build({'lib/checkout.dart': source});
        expect(result.succeeded, isFalse, reason: source);
        expect(result.outputs, isEmpty, reason: source);
      }
    });

    test('is not written once its root has no @Log class', () async {
      final builder = _logBuilder();
      await _build({'lib/checkout.dart': good}, builder: builder);
      final result = await _build({
        'lib/checkout.dart': '$_core\nclass Checkout {}\n',
        'bin/commands.dart': bin,
      }, builder: builder);
      expect(result.succeeded, isTrue);
      expect(result.outputs, [_binLogs]);
    });
  });
}
