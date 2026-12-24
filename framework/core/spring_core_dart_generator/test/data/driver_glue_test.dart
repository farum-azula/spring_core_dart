// The glue the generator writes for a database driver package: a module of
// an application that depends on `sqlite3` and on spring_boot_starter_data
// gets the starter's template (resolved with the library's import
// prefixes) and a `JdbcDriver` bean definition; without either dependency,
// or without the starter's template, nothing is added. The starter may be
// one the application only reaches (through a package it lists); the driver
// package is always the application's own.
//
// The glue of `sqlite3` is two libraries beside the module's, one for the web
// and one for the other platforms: the module imports the one of its build.
//
// The starter and `sqlite3` are replaced by small fakes: the generated code
// must compile against the signatures the real templates use.
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';
import '../support/real_sources.dart';

const _template =
    'spring_boot_starter_data|'
    'lib/src/jdbc/drivers/sqlite3.dart.tmpl';

const _webTemplate =
    'spring_boot_starter_data|'
    'lib/src/jdbc/drivers/sqlite3_web.dart.tmpl';

const _starterFake = '''
import 'package:spring_core_dart/spring_core_dart.dart';

export 'package:spring_core_dart/spring_core_dart.dart';

abstract interface class JdbcDriver {}

final class SqlError implements Exception {
  const SqlError(this.message, {this.vendorCode, this.extendedCode});
  final String message;
  final int? vendorCode;
  final int? extendedCode;
}

enum SqliteOpenMode { readOnly, readWrite, readWriteCreate }

abstract interface class SqliteBinding {
  SqliteDatabase open(
    String filename, {
    SqliteOpenMode mode = SqliteOpenMode.readWriteCreate,
    bool uri = false,
  });
}

abstract interface class SqliteDatabase {
  void execute(String sql, [List<Object?> parameters = const []]);
  ({List<String> columns, List<List<Object?>> rows}) select(
    String sql, [
    List<Object?> parameters = const [],
  ]);
  SqliteCursor cursor(String sql, [List<Object?> parameters = const []]);
  int get updatedRows;
  int get lastInsertRowId;
  bool get autocommit;
  void close();
}

abstract interface class SqliteCursor {
  List<String> get columns;
  List<Object?>? next();
  void close();
}

final class SqliteJdbcDriver implements JdbcDriver {
  SqliteJdbcDriver(this.binding);
  final SqliteBinding binding;
}

class ConditionalOnMissingBean implements Condition {
  const ConditionalOnMissingBean.named(this.name);
  final String name;

  @override
  bool matches(ConditionContext context) => true;
}
''';

const _starterWebFake = '''
import 'dart:typed_data';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

abstract interface class SqliteWebBinding {
  Future<SqliteWebModule> load(Uint8List module);
}

abstract interface class SqliteWebModule implements SqliteBinding {
  Future<SqliteWebFiles> openFiles(String name, SqliteFileLocks locks);
}

abstract interface class SqliteWebFiles implements SqliteBinding {
  Future<void> flush();
  Future<void> close();
  void discard();
}

final class SqliteFileLocks {
  static const none = 0;
  void wrote() {}
  bool lock(Object handle, String path, int level) => true;
  void unlock(Object handle, String path, int level) {}
  bool isReserved(String path) => false;
}

final class SqliteWebJdbcDriver implements JdbcDriver {
  SqliteWebJdbcDriver.inContext(this.binding, DependencyResolver beans);
  final SqliteWebBinding binding;
}
''';

const _sqlite3Fake = '''
class SqliteException implements Exception {
  SqliteException({required this.extendedResultCode, required this.message});
  final String message;
  final int extendedResultCode;
  int get resultCode => extendedResultCode & 0xFF;
}

enum OpenMode { readOnly, readWrite, readWriteCreate }

class Row {
  dynamic columnAt(int i) => null;
}

class ResultSet {
  List<String> get columnNames => [];
  List<List<Object?>> get rows => [];
}

abstract class IteratingCursor implements Iterator<Row> {
  List<String> get columnNames;
}

abstract class PreparedStatement {
  IteratingCursor selectCursor([List<Object?> parameters = const []]);
  void close();
}

final class AllowedArgumentCount {
  const AllowedArgumentCount(this.allowedArgs);
  const AllowedArgumentCount.any() : allowedArgs = -1;
  final int allowedArgs;
}

abstract class SqliteArguments implements List<Object?> {}

abstract class Database {
  void execute(String sql, [List<Object?> parameters = const []]);
  ResultSet select(String sql, [List<Object?> parameters = const []]);
  PreparedStatement prepare(String sql);
  void createFunction({
    required String functionName,
    required Object? Function(SqliteArguments arguments) function,
    AllowedArgumentCount argumentCount = const AllowedArgumentCount.any(),
    bool deterministic = false,
    bool directOnly = true,
    bool subtype = false,
  });
  int get updatedRows;
  int get lastInsertRowId;
  bool get autocommit;
  void close();
}

abstract class Sqlite3 {
  Database open(
    String filename, {
    String? vfs,
    OpenMode mode = OpenMode.readWriteCreate,
    bool uri = false,
    bool? mutex,
  });
}

const Sqlite3 sqlite3 = _Sqlite3();

class _Sqlite3 implements Sqlite3 {
  const _Sqlite3();

  @override
  Database open(
    String filename, {
    String? vfs,
    OpenMode mode = OpenMode.readWriteCreate,
    bool uri = false,
    bool? mutex,
  }) => throw UnimplementedError();
}
''';

// The library of the web, which shares most types with the native one.
const _wasmFake = '''
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

export 'package:sqlite3/sqlite3.dart'
    show AllowedArgumentCount, IteratingCursor, OpenMode, SqliteException;

typedef CommonDatabase = Database;
typedef CommonPreparedStatement = PreparedStatement;

abstract class WasmSqlite3 implements Sqlite3 {
  static Future<WasmSqlite3> load(Uint8List source) =>
      throw UnimplementedError();
  void registerVirtualFileSystem(
    VirtualFileSystem vfs, {
    bool makeDefault = false,
  });
  void unregisterVirtualFileSystem(VirtualFileSystem vfs);
}

abstract final class SqlError {
  static const SQLITE_BUSY = 5;
  static const SQLITE_NOTFOUND = 12;
}

abstract final class SqlFlag {
  static const SQLITE_OPEN_DELETEONCLOSE = 8;
}

final class VfsException implements Exception {
  const VfsException(this.returnCode);
  final int returnCode;
}

base class Sqlite3Filename {
  Sqlite3Filename(this.path);
  final String? path;
}

typedef XOpenResult = ({int outFlags, VirtualFileSystemFile file});

abstract base class VirtualFileSystem {
  VirtualFileSystem(this.name);
  final String name;
  XOpenResult xOpen(Sqlite3Filename path, int flags);
  void xDelete(String path, int syncDir);
  int xAccess(String path, int flags);
  String xFullPathName(String path);
  void xRandomness(Uint8List target);
  void xSleep(Duration duration);
  DateTime xCurrentTime();
}

abstract interface class VirtualFileSystemFile {
  void xClose();
  void xRead(Uint8List target, int fileOffset);
  void xWrite(Uint8List buffer, int fileOffset);
  void xTruncate(int size);
  void xSync(int flags);
  int xFileSize();
  void xLock(int mode);
  void xUnlock(int mode);
  int xCheckReservedLock();
  int get xDeviceCharacteristics;
}

extension type const SqliteFileControl(int op) implements int {}

abstract interface class VirtualFileSystemFileV1
    implements VirtualFileSystemFile {
  int xFileControl(SqliteFileControl op, int ptr);
  int get xSectorSize;
}

final class InMemoryFileSystem extends VirtualFileSystem {
  InMemoryFileSystem() : super('dart-memory');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class IndexedDbFileSystem extends VirtualFileSystem {
  IndexedDbFileSystem._() : super('indexeddb');

  static Future<IndexedDbFileSystem> open({
    required String dbName,
    bool writeAutomatically = true,
  }) => throw UnimplementedError();

  Future<void> flush() async {}
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
''';

const _scan = r'''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:pkg/spring_gen/src/beans.spring.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''';

const _service = '''
import 'package:spring_core_dart/spring_core_dart.dart';

@Service()
class Greeter {}
''';

String _pubspec({
  bool sqlite = true,
  bool starter = true,
  bool dev = false,
}) {
  final dependencies = [
    if (starter) '  spring_boot_starter_data: any',
    if (sqlite && !dev) '  sqlite3: any',
  ];
  return [
    'name: pkg',
    'dependencies:',
    ...dependencies,
    if (sqlite && dev) ...['dev_dependencies:', '  sqlite3: any'],
  ].join('\n');
}

Map<String, Object> _sources({
  String? pubspec,
}) => {
  'pkg|pubspec.yaml': pubspec ?? _pubspec(),
  'spring_boot_starter_data|lib/spring_boot_starter_data.dart': _starterFake,
  'spring_boot_starter_data|lib/sqlite_web.dart': _starterWebFake,
  'sqlite3|lib/sqlite3.dart': _sqlite3Fake,
  'sqlite3|lib/wasm.dart': _wasmFake,
  'pkg|lib/src/beans.dart': _scan,
  'pkg|lib/src/service.dart': _service,
};

// An application (`publish_to: none`) that lists [direct], with `via`, a
// package bringing [through].
Map<String, Object> _application({
  required List<String> direct,
  List<String> through = const [],
}) => {
  ..._sources(
    pubspec: [
      'name: pkg',
      'publish_to: none',
      'dependencies:',
      for (final name in direct) '  $name: any',
    ].join('\n'),
  ),
  'via|pubspec.yaml': [
    'name: via',
    'dependencies:',
    for (final name in through) '  $name: any',
  ].join('\n'),
  'postgres|lib/postgres.dart': '',
};

Future<String> _build(
  Map<String, Object> sources, {
  bool template = true,
  bool webTemplate = true,
  void Function(String line)? onLog,
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  // The isolate's sources include the real starter: its real template is
  // the one under test.
  await loadRealPubspecs(readerWriter);
  final own = await loadRealSources(readerWriter, sources);
  // Without a pubspec every package of the config counts as reached, and
  // the Supabase starter declares a data store with the real starter's
  // types, which the fake does not have.
  readerWriter.testing.delete(
    AssetId(
      'spring_boot_starter_supabase',
      'lib/spring_auto_configuration.dart',
    ),
  );
  if (!template) {
    readerWriter.testing.delete(AssetId.parse(_template));
  }
  if (!webTemplate) {
    readerWriter.testing.delete(AssetId.parse(_webTemplate));
  }
  final result = await testBuilder(
    SpringBuilder(generations: packageGenerations),
    own,
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
    onLog: onLog == null ? null : (record) => onLog(record.message),
  );
  expect(result.errors, isEmpty);
  return moduleText(result);
}

String _normalize(String code) => code.replaceAll(RegExp(r'\s'), '');

void main() {
  group('with sqlite3 and the starter among the dependencies', () {
    late String output;

    setUpAll(() async => output = await _build(_sources()));

    String file(String name) =>
        moduleSources(output)['pkg|lib/spring_gen/src/$name'] ??
        (throw StateError('$name was not written'));

    String module() => file('beans.spring.dart');
    String native() => file('beans.spring.sqlite_native.dart');
    String web() => file('beans.spring.sqlite_web.dart');

    // The prefix of the import of [library] in [source].
    String prefix(String source, String library) => RegExp(
      "import '${RegExp.escape(library)}'\\s+as (_i\\d+);",
    ).firstMatch(source)![1]!;

    test('the glue is in two libraries of its own, for the web and for the '
        'other platforms', () {
      for (final library in [native(), web()]) {
        for (final name in [
          r'class _$Sqlite3Binding',
          r'class _$Sqlite3Database',
          r'class _$Sqlite3Cursor',
          r'_$sqlite3Guard<T>',
        ]) {
          expect(library, contains(name));
        }
        expect(library, isNot(contains('part of')));
      }
      expect(module(), isNot(contains('Sqlite3')));
      expect(module(), isNot(contains('package:sqlite3/')));
      expect(native(), isNot(contains('wasm')));
      expect(web(), isNot(contains('package:sqlite3/sqlite3.dart')));
    });

    test('the module imports the one of its platform', () {
      expect(
        _normalize(module()),
        contains(
          _normalize(
            "import 'beans.spring.sqlite_native.dart' "
            "if (dart.library.js_interop) 'beans.spring.sqlite_web.dart' as",
          ),
        ),
      );
    });

    test('the symbols get the library import prefixes', () {
      expect(output, isNot(contains('{{')));
      expect(output, isNot(contains('}}')));
      const starter =
          'package:spring_boot_starter_data/spring_boot_starter_data.dart';
      final s = prefix(native(), 'package:sqlite3/sqlite3.dart');
      final d = prefix(native(), starter);
      expect(native(), contains('$s.sqlite3.open('));
      expect(native(), contains('$s.OpenMode.values.byName(mode.name)'));
      expect(native(), contains('on $s.SqliteException catch'));
      expect(native(), contains('implements $d.SqliteBinding'));
      expect(native(), contains('$d.SqlError('));
      expect(native(), contains('$d.SqliteJdbcDriver('));
      final w = prefix(web(), 'package:sqlite3/wasm.dart');
      final b = prefix(
        web(),
        'package:spring_boot_starter_data/sqlite_web.dart',
      );
      expect(web(), contains('$w.WasmSqlite3.load('));
      expect(web(), contains('$w.IndexedDbFileSystem.open('));
      expect(web(), contains('implements $b.SqliteWebBinding'));
      expect(web(), contains('$b.SqliteWebJdbcDriver.inContext('));
    });

    test('the documentation of the template is not copied', () {
      expect(output, isNot(contains('Placeholder syntax')));
      expect(output, isNot(contains('NOT a Dart library')));
      expect(output, isNot(contains('this is NOT')));
    });

    test('a JdbcDriver bean definition, once per bean name', () {
      final code = _normalize(module());
      expect(code, contains("name:r'sqlite3JdbcDriver'"));
      expect(code, contains('BeanDefinition<'));
      expect(
        code,
        contains(RegExp(r'create:\(r\)=>_i\d+\.sqlite3JdbcDriver\(r\)')),
      );
      expect(code, contains(".named(r'sqlite3JdbcDriver')"));
      expect(code, contains('JdbcDriver],'));
      expect(RegExp(r'JdbcDriver>\(').allMatches(output), hasLength(1));
    });

    test('the generated code compiles against the fakes', () async {
      final errors = await resolveSources<List<String>>(
        {
          for (final MapEntry(:key, :value) in _sources().entries)
            key: value as String,
          ...moduleSources(output),
        },
        (resolver) async => [
          for (final name in [
            'beans.spring.dart',
            'beans.spring.sqlite_native.dart',
            'beans.spring.sqlite_web.dart',
          ])
            if (await moduleErrors(
                  await resolver.libraryFor(
                    AssetId('pkg', 'lib/spring_gen/src/$name'),
                  ),
                )
                case ErrorsResult(:final diagnostics))
              for (final diagnostic in diagnostics)
                if (diagnostic.severity == Severity.error)
                  '$name: ${diagnostic.message}',
        ],
        rootPackage: 'pkg',
        resolverFor: 'pkg|lib/spring_gen/src/beans.spring.dart',
        readAllSourcesFromFilesystem: true,
      );
      expect(errors, isEmpty);
    });
  });

  test('with a starter that has no web template yet: the glue is in the '
      'module', () async {
    final output = await _build(_sources(), webTemplate: false);
    expect(
      moduleSources(output).keys.where((path) => path.contains('sqlite')),
      isEmpty,
    );
    expect(output, contains(r'class _$Sqlite3Binding'));
    expect(
      _normalize(output),
      contains(r'create:(r)=>_$sqlite3JdbcDriver()'),
    );
    expect(output, isNot(contains('dart.library')));
  });

  group('with a sqlite3', () {
    // What was written over sqlite3 [version], and what the build said of it.
    Future<(String, List<String>)> built(String version) async {
      final logged = <String>[];
      final output = await _build(
        _sources()
          ..['sqlite3|pubspec.yaml'] = 'name: sqlite3\nversion: $version\n',
        onLog: logged.add,
      );
      return (output, [...logged.where((line) => line.contains('sqlite3'))]);
    }

    test('too old for the web: the native glue only, and a line that names '
        'the version to upgrade to', () async {
      final (output, logged) = await built('3.7.9');
      expect(
        moduleSources(output).keys.where((path) => path.contains('sqlite')),
        isEmpty,
      );
      expect(output, contains(r'class _$Sqlite3Binding'));
      expect(output, isNot(contains('wasm.dart')));
      expect(
        logged.single,
        allOf(contains('sqlite3 3.7.9'), contains('sqlite3 3.8.0 or later')),
      );
    });

    test('of the first version the web needs: both, and no word', () async {
      final (output, logged) = await built('3.8.0');
      expect(
        moduleSources(output).keys.where((path) => path.contains('sqlite')),
        hasLength(2),
      );
      expect(logged, isEmpty);
    });
  });

  group('nothing is written', () {
    Future<void> expectNoGlue(
      Map<String, Object> sources, {
      bool template = true,
    }) async {
      final output = await _build(sources, template: template);
      expect(output, isNot(contains('sqlite3')));
      expect(output, isNot(contains('Sqlite3')));
      expect(output, isNot(contains('JdbcDriver')));
      expect(output, isNot(contains('dart.library')));
      expect(
        moduleSources(output).keys.where((path) => path.contains('sqlite')),
        isEmpty,
      );
    }

    test('without sqlite3 among the dependencies', () async {
      await expectNoGlue(_sources(pubspec: _pubspec(sqlite: false)));
    });

    test('with sqlite3 only as a dev dependency of a lib/ module', () async {
      await expectNoGlue(_sources(pubspec: _pubspec(dev: true)));
    });

    test('without the starter among the dependencies', () async {
      await expectNoGlue(_sources(pubspec: _pubspec(starter: false)));
    });

    test('without the starter template', () async {
      await expectNoGlue(_sources(), template: false);
    });

    test('without a readable pubspec', () async {
      await expectNoGlue(_sources()..remove('pkg|pubspec.yaml'));
    });
  });
  // The PostgreSQL glue is the starter's real template; the packages are
  // empty libraries: only what the generator writes is checked here (the
  // starter's own tests compile it against the real `postgres` package).
  group('with postgres and the starter among the dependencies', () {
    late String output;

    setUpAll(
      () async => output = await _build({
        ..._sources(
          pubspec: [
            'name: pkg',
            'dependencies:',
            '  spring_boot_starter_data: any',
            '  postgres: any',
          ].join('\n'),
        ),
        'postgres|lib/postgres.dart': '',
      }),
    );

    test('the glue and a JdbcDriver bean are written', () {
      expect(output, contains(r'class _$PostgresBinding'));
      expect(output, contains(r'class _$PostgresSession'));
      final code = _normalize(output);
      expect(code, contains("name:r'postgresJdbcDriver'"));
      expect(code, contains(r'create:(r)=>_$postgresJdbcDriver()'));
      expect(code, contains(".named(r'postgresJdbcDriver')"));
      // No SQLite glue: sqlite3 is not a dependency.
      expect(output, isNot(contains('Sqlite3')));
    });

    test('the symbols of the package, of the starter and of dart:io get '
        'the library import prefixes', () {
      expect(output, isNot(contains('{{')));
      final postgres = RegExp(
        r"import 'package:postgres/postgres.dart' as (_i\d+);",
      ).firstMatch(output);
      final io = RegExp(r"import 'dart:io' as (_i\d+);").firstMatch(output);
      final async = RegExp(
        r"import 'dart:async' as (_i\d+);",
      ).firstMatch(output);
      expect(postgres, isNotNull);
      expect(io, isNotNull);
      expect(async, isNotNull);
      expect(output, contains('${postgres![1]}.Connection.open('));
      expect(output, contains('error is ${postgres[1]}.ServerException'));
      expect(output, contains('${io![1]}.SecurityContext('));
      expect(output, contains('${async![1]}.TimeoutException'));
    });
  });

  group('the starter reached through another package', () {
    test('with postgres listed by the application: the glue is '
        'written', () async {
      final output = await _build(
        _application(
          direct: ['via', 'postgres'],
          through: ['spring_boot_starter_data'],
        ),
      );
      expect(output, contains(r'class _$PostgresBinding'));
      expect(_normalize(output), contains("name:r'postgresJdbcDriver'"));
      expect(
        output,
        contains(
          'package:spring_boot_starter_data/spring_boot_starter_data.dart',
        ),
      );
      expect(output, isNot(contains('Sqlite3')));
    });

    test('with postgres reached only through that package: no '
        'glue', () async {
      final output = await _build(
        _application(
          direct: ['via'],
          through: ['spring_boot_starter_data', 'postgres'],
        ),
      );
      expect(output, isNot(contains('JdbcDriver')));
    });

    test('with the starter listed and postgres reached only through '
        'another package: no glue', () async {
      final output = await _build(
        _application(
          direct: ['spring_boot_starter_data', 'via'],
          through: ['postgres'],
        ),
      );
      expect(output, isNot(contains('JdbcDriver')));
    });

    test('with neither the starter nor postgres: no glue', () async {
      final output = await _build(_application(direct: ['via']));
      expect(output, isNot(contains('JdbcDriver')));
    });

    test('with postgres listed but no starter reached: no glue', () async {
      final output = await _build(_application(direct: ['via', 'postgres']));
      expect(output, isNot(contains('JdbcDriver')));
    });

    test('in the lib/ of a published package: no glue (pub.dev checks '
        'its imports against its dependencies)', () async {
      final sources = _application(
        direct: ['via', 'postgres'],
        through: ['spring_boot_starter_data'],
      );
      sources['pkg|pubspec.yaml'] = (sources['pkg|pubspec.yaml']! as String)
          .replaceFirst('publish_to: none\n', '');
      final output = await _build(sources);
      expect(output, isNot(contains('JdbcDriver')));
    });
  });
}
