// What the generator writes for the entity callback classes of a module:
// one `EntityCallbackTypes` bean giving, for a callback of each public,
// non-generic class that implements a callback interface, the
// `ClassType` of the interface's type argument (the runtime calls a
// callback for the instances of that type and cannot read it from the
// class). Private and generic classes are left out.
//
// The sources use the real starter, so the generated code is checked
// against the real runtime API.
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

const _header =
    "import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';\n"
    "import 'package:spring_core_dart/spring_core_dart.dart';\n";

Future<TestBuilderResult> _build(Map<String, Object> sources) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  return await testBuilder(
    SpringBuilder(generations: packageGenerations, proxyMode: ProxyMode.none),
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

/// The generated source for [model], a library of the scanned package.
Future<String> _generate(String model) async {
  final result = await _build({
    'lib/src/beans.dart': _scan,
    'lib/src/model.dart': '$_header$model',
  });
  expect(result.errors, isEmpty);
  return moduleText(
    result,
    AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
  );
}

/// The compile errors of [generated], the output for [model].
Future<List<String>> _compileErrors(String model, String generated) =>
    resolveSources<List<String>>(
      {
        'pkg|lib/src/beans.dart': _scan,
        'pkg|lib/src/model.dart': '$_header$model',
        ...moduleSources(generated),
      },
      (resolver) async {
        final library = await resolver.libraryFor(
          AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
        );
        final result = await moduleErrors(library);
        return [
          if (result case ErrorsResult(:final diagnostics))
            for (final diagnostic in diagnostics)
              if (diagnostic.severity == Severity.error) diagnostic.message,
        ];
      },
      rootPackage: 'pkg',
      resolverFor: 'pkg|lib/spring_gen/src/beans.spring.dart',
      readAllSourcesFromFilesystem: true,
    );

const _model = '''
@Table('books')
class Book {
  Book({required this.title, this.id});

  @Id()
  int? id;

  String title;
}

// A callback bean of one entity.
@Component()
class TrimTitles implements BeforeSaveCallback<Book> {
  @override
  Book onBeforeSave(Book book) => book..title = book.title.trim();
}

// Two kinds of one entity type: one entry.
@Component()
class BookReads implements AfterConvertCallback<Book>, AfterSaveCallback<Book> {
  @override
  Book onAfterConvert(Book book) => book;

  @override
  Book onAfterSave(Book book) => book;
}

// A base for every aggregate, abstract: its subclasses anywhere match it.
abstract class EveryAggregate implements BeforeConvertCallback<Object> {}

// Private and generic classes cannot be named or have no one type.
class _Hidden implements AfterDeleteCallback<Book> {
  @override
  Book onAfterDelete(Book book) => book;
}

class Stamp<T extends Object> implements BeforeDeleteCallback<T> {
  @override
  T onBeforeDelete(T aggregate) => aggregate;
}

final hidden = _Hidden();
''';

void main() {
  group('EntityCallbackTypes', () {
    late String generated;

    setUpAll(() async => generated = await _generate(_model));

    String normalized() => _normalize(generated);

    test('one bean gives the entity type of each public callback class', () {
      expect(
        normalized(),
        _has(
          'BeanDefinition<EntityCallbackTypes>('
          "name: r'entityCallbackTypes#pkgBeans',",
        ),
      );
      expect(
        normalized(),
        _has(
          'EntityCallbackTypes((callback) => '
          'callback is TrimTitles ? const ClassType<Book>() : '
          'callback is BookReads ? const ClassType<Book>() : '
          'callback is EveryAggregate ? const ClassType<Object>() : null)',
        ),
      );
    });

    test('private and generic classes are left out', () {
      expect(generated, isNot(contains('_Hidden')));
      expect(generated, isNot(contains('callback is Stamp')));
    });

    test('the output compiles against the starter', () async {
      expect(await _compileErrors(_model, generated), isEmpty);
    });
  });

  test('a module without callback classes has no such bean', () async {
    final generated = await _generate('''
@Table('books')
class Book {
  @Id()
  int? id;
}
''');
    expect(generated, isNot(contains('EntityCallbackTypes')));
  });
}
