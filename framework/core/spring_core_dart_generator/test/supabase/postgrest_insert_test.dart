// @PostgrestInsert of spring_boot_starter_supabase: a store's own query
// annotation that inserts (@QueryAnnotation(inserts: true)), written as a
// constant StoreQueryMethod naming the parameter it inserts, and checked
// by the build in the starter's words, every misuse of an application in
// one report: the parameter and the result, the onConflict columns, a
// merge without a key, into an entity with @Version, @CreatedDate or
// @CreatedBy, or on other columns than an id that is always set, an
// aggregate root, @PostgrestUpdate or @PostgrestQuery beside it, another
// store's repository and a method outside a repository.
//
// The sources use the real starters, so the generated code is checked
// against their real API.
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';

const _scan = r'''
import 'package:pkg/spring_gen/src/beans.spring.dart';
import 'package:spring_core_dart/spring_core_dart.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''';

const _header = '''
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
''';

const _entities = '''
enum Unit { celsius, kelvin }

@Table('readings')
class Reading {
  Reading({required this.id, required this.sensor, required this.takenAt});

  @Id()
  String id;

  String sensor;
  double value = 0;
  Unit unit = Unit.celsius;
  DateTime takenAt;
}

@Table('measures')
class Measure {
  @Id()
  int? id;

  String sensor = '';
  DateTime? takenAt;
}

@Table('gauges')
class Gauge {
  @Id()
  int? id;

  @Version()
  int version = 0;

  String sensor = '';
}

@Table('logs')
class Log {
  @Id()
  int? id;

  String text = '';

  @CreatedDate()
  DateTime? createdAt;

  @CreatedBy()
  String? createdBy;
}

@Table('stations')
class Station {
  @Id()
  int? id;

  String name = '';

  @MappedCollection()
  List<Sensor> sensors = [];
}

@Table('sensors')
class Sensor {
  String name = '';
}
''';

Future<TestBuilderResult> _build(String model) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  return await testBuilder(
    SpringBuilder(generations: packageGenerations),
    {
      'pkg|lib/src/beans.dart': _scan,
      'pkg|lib/src/model.dart': '$_header$_entities$model',
    },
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

/// The generated module of [model].
Future<String> _generate(String model) async {
  final result = await _build(model);
  expect(result.errors, isEmpty);
  return _normalize(
    moduleText(result, AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart')),
  );
}

/// The build errors of [model].
Future<String> _errors(String model) async =>
    (await _build(model)).errors.join('\n');

void main() {
  test('a method with @PostgrestInsert is a constant StoreQueryMethod '
      'naming the parameter it inserts, and a one-line call', () async {
    final output = await _generate('''
@UseStore('supabase')
abstract interface class Readings implements DataRepository<Reading, String> {
  @PostgrestInsert()
  Future<List<Reading>> insertNew(List<Reading> readings);

  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<int> record(Iterable<Reading> readings);

  @PostgrestInsert()
  Future<Reading?> insertOne(Reading reading);

  @PostgrestInsert()
  Future<bool> inserted(Reading reading);

  @PostgrestInsert()
  Future<void> quietly(Set<Reading> readings);
}
''');
    expect(output, _has('PostgrestInsert()'));
    expect(
      output,
      _has(
        "PostgrestInsert(onConflict: [r'id'], duplicates: Duplicates.merge)",
      ),
    );
    expect(output, _has("inserts: r'readings'"));
    expect(output, _has("inserts: r'reading'"));
    expect(output, _has("store: r'supabase'"));
    expect(output, _has("annotationName: r'PostgrestInsert'"));
    expect(
      output,
      _has(
        'Future<List<Reading>> insertNew(List<Reading> readings) => '
        'this.operations.storeQuery<List<Reading>>(_insertNew, [readings]);',
      ),
    );
    expect(
      output,
      _has(
        'Future<Reading?> insertOne(Reading reading) => '
        'this.operations.storeQuery<Reading?>(_insertOne, [reading]);',
      ),
    );
    expect(
      output,
      _has(
        'Future<void> quietly(Set<Reading> readings) => '
        'this.operations.storeQuery<void>(_quietly, [readings]);',
      ),
    );
  });

  test('a merge on the columns of a key, a property with an id the '
      'database gives, and an insert with audited creation build', () async {
    final output = await _generate('''
@UseStore('supabase')
abstract interface class Measures implements DataRepository<Measure, int> {
  @PostgrestInsert(onConflict: ['sensor', 'taken_at'], duplicates: Duplicates.merge)
  Future<List<Measure>> record(List<Measure> measures);
}

@UseStore('supabase')
abstract interface class Logs implements DataRepository<Log, int> {
  @PostgrestInsert()
  Future<List<Log>> append(List<Log> logs);
}

@UseStore('supabase')
abstract interface class Gauges implements DataRepository<Gauge, int> {
  @PostgrestInsert(onConflict: ['id'])
  Future<List<Gauge>> add(List<Gauge> gauges);
}
''');
    expect(output, _has("onConflict: [r'sensor', r'taken_at']"));
  });

  group('each misuse, in the words of the starter', () {
    Future<void> refused(String methods, String message) async {
      final errors = await _errors('''
@UseStore('supabase')
abstract interface class Readings implements DataRepository<Reading, String> {
$methods
}
''');
      expect(errors, contains(message));
    }

    test('a merge into an entity with @Version', () async {
      final errors = await _errors('''
@UseStore('supabase')
abstract interface class Gauges implements DataRepository<Gauge, int> {
  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<List<Gauge>> record(List<Gauge> gauges);
}
''');
      expect(
        errors,
        contains(
          'Gauges.record: @PostgrestInsert merges into Gauge, which has '
          '@Version (version): the merge cannot say version = version + 1, '
          'so the optimistic lock would be bypassed. Skip the rows already '
          'there (Duplicates.ignore), or change them with save',
        ),
      );
    });

    test('a merge into an entity with @CreatedDate and @CreatedBy', () async {
      final errors = await _errors('''
@UseStore('supabase')
abstract interface class Logs implements DataRepository<Log, int> {
  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<void> record(List<Log> logs);
}
''');
      expect(
        errors,
        contains(
          'Logs.record: @PostgrestInsert merges into Log, which has '
          '@CreatedDate (createdAt) and @CreatedBy (createdBy): a merge sets '
          'every column it sends, so a row already there would lose when '
          'and by whom it was created. Skip the rows already there '
          '(Duplicates.ignore), or change them with save or @PostgrestUpdate',
        ),
      );
    });

    test('an aggregate root', () async {
      final errors = await _errors('''
@UseStore('supabase')
abstract interface class Stations implements DataRepository<Station, int> {
  @PostgrestInsert()
  Future<void> add(List<Station> stations);
}
''');
      expect(
        errors,
        contains(
          'Stations.add: @PostgrestInsert inserts Station, which has a '
          '@MappedCollection: a root and its children are written together, '
          "in a transaction, and every call of the database's REST API is a "
          'transaction of its own. Write the aggregate in one database '
          'function called with @Procedure, or use the SQL path '
          '(spring.supabase.db.url)',
        ),
      );
    });

    test('a column the entity does not have, with the closest one', () async {
      await refused(
        "@PostgrestInsert(onConflict: ['senser']) "
            'Future<void> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert names the column senser in '
            'onConflict, which Reading has no property for; did you mean '
            "'sensor'? (its columns: id, sensor, value, unit, taken_at)",
      );
    });

    test('a property where a column goes', () async {
      await refused(
        "@PostgrestInsert(onConflict: ['takenAt']) "
            'Future<void> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert names takenAt in onConflict, the '
            'property of the column taken_at: onConflict names columns, as '
            'the REST API does (its columns: id, sensor, value, unit, '
            'taken_at)',
      );
    });

    test('a column named twice', () async {
      await refused(
        "@PostgrestInsert(onConflict: ['id', 'id']) "
            'Future<void> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert names the column id twice in '
            'onConflict',
      );
    });

    test('a merge without onConflict', () async {
      await refused(
        '@PostgrestInsert(duplicates: Duplicates.merge) '
            'Future<void> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert merges without onConflict: name the '
            "columns a row already there is found by (onConflict: ['id']), "
            'those of a unique constraint or of the primary key',
      );
    });

    test('a merge on other columns than an id that is always set', () async {
      await refused(
        "@PostgrestInsert(onConflict: ['sensor', 'taken_at'], "
            'duplicates: Duplicates.merge) '
            'Future<void> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert merges on sensor, taken_at, and the '
            'id of Reading (id) is always set: a merge sets every column it '
            "sends, so the row already there would take the new row's id. "
            "Merge on the id (onConflict: ['id']), or make the id nullable "
            'for the database to give it',
      );
    });

    test('a parameter that is not the entity or a list of it', () async {
      await refused(
        '@PostgrestInsert() Future<void> add(List<String> ids);',
        "Readings.add: @PostgrestInsert inserts its parameter 'ids' "
            '(List<String>), which is neither Reading nor a List of Reading: '
            'take the rows to insert',
      );
      await refused(
        '@PostgrestInsert() Future<void> add(Reading? reading);',
        "Readings.add: @PostgrestInsert inserts its parameter 'reading' "
            '(Reading?), which is neither Reading nor a List of Reading',
      );
    });

    test('more than one parameter, or none', () async {
      await refused(
        '@PostgrestInsert() Future<void> add(Reading reading, int page);',
        'Readings.add: @PostgrestInsert inserts the aggregates of its one '
            'parameter, and the method has 2: take one, a Reading or a List '
            'of them',
      );
      await refused(
        '@PostgrestInsert() Future<void> add();',
        'Readings.add: @PostgrestInsert inserts the aggregates of its one '
            'parameter, and the method has 0',
      );
    });

    test('a result a list cannot give', () async {
      await refused(
        '@PostgrestInsert() Future<bool> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert inserts a list of Reading, and '
            'returns Future<void> (nothing), Future<List<Reading>> (the rows '
            'written) or Future<int> (how many were written)',
      );
    });

    test('a result one entity cannot give', () async {
      await refused(
        '@PostgrestInsert() Future<Reading> add(Reading reading);',
        'Readings.add: @PostgrestInsert inserts one Reading, and returns '
            'Future<void> (nothing), Future<Reading?> (the row written, null '
            'when it was not) or Future<bool> (whether it was written)',
      );
      await refused(
        '@PostgrestInsert() Future<List<Reading>> add(Reading reading);',
        'Readings.add: @PostgrestInsert inserts one Reading, and returns',
      );
    });

    test('@PostgrestUpdate beside it', () async {
      await refused(
        "@PostgrestUpdate('{\"sensor\": \"a\"}') @PostgrestInsert() "
            'Future<void> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert inserts rows, and @PostgrestUpdate '
            'changes the rows of a @PostgrestQuery: remove @PostgrestUpdate',
      );
    });

    test('@PostgrestQuery beside it, one problem of the report', () async {
      final errors = await _errors('''
@UseStore('supabase')
abstract interface class Readings implements DataRepository<Reading, String> {
  @PostgrestQuery('id=eq.x') @PostgrestInsert()
  Future<void> add(List<Reading> readings);
}
''');
      expect(
        errors,
        contains(
          'Readings.add: @PostgrestQuery and @PostgrestInsert on one method: '
          'it runs one query; keep one',
        ),
      );
      expect(errors, isNot(contains('leaves out the parameter')));
    });

    test('@Query or @Procedure beside it', () async {
      await refused(
        "@Query('select 1') @PostgrestInsert() "
            'Future<void> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert and @Query on one method',
      );
      await refused(
        "@Procedure('add') @PostgrestInsert() "
            'Future<void> add(List<Reading> readings);',
        'Readings.add: @PostgrestInsert and @Procedure on one method',
      );
    });
  });

  test('on a repository of another store', () async {
    final errors = await _errors('''
@UseStore('memory')
abstract interface class Readings implements DataRepository<Reading, String> {
  @PostgrestInsert()
  Future<void> add(List<Reading> readings);
}
''');
    expect(errors, contains('Readings.add: @PostgrestInsert'));
    expect(errors, contains('supabase'));
  });

  test('outside a repository', () async {
    final errors = await _errors('''
@Component()
class Importer {
  @PostgrestInsert()
  Future<void> add(List<Reading> readings) async {}
}

abstract interface class Plain {
  @PostgrestInsert()
  Future<void> add(List<Reading> readings);
}
''');
    expect(
      errors,
      contains('@PostgrestInsert on Importer.add: Importer is no repository'),
    );
    expect(
      errors,
      contains('@PostgrestInsert on Plain.add: Plain is no repository'),
    );
  });

  test('every misuse of the application is in one report', () async {
    final result = await _build('''
@UseStore('supabase')
abstract interface class Readings implements DataRepository<Reading, String> {
  @PostgrestInsert(onConflict: ['senser'])
  Future<void> misnamed(List<Reading> readings);

  @PostgrestInsert(duplicates: Duplicates.merge)
  Future<void> keyless(List<Reading> readings);

  @PostgrestInsert()
  Future<Reading> notNullable(Reading reading);
}

@UseStore('supabase')
abstract interface class Gauges implements DataRepository<Gauge, int> {
  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<List<Gauge>> record(List<Gauge> gauges);
}

@UseStore('supabase')
abstract interface class Logs implements DataRepository<Log, int> {
  @PostgrestInsert(onConflict: ['id'], duplicates: Duplicates.merge)
  Future<void> record(List<Log> logs);
}
''');
    expect(result.errors, hasLength(1));
    final errors = result.errors.single;
    for (final problem in [
      'Readings.misnamed: @PostgrestInsert names the column senser',
      'Readings.keyless: @PostgrestInsert merges without onConflict',
      'Readings.notNullable: @PostgrestInsert inserts one Reading',
      'Gauges.record: @PostgrestInsert merges into Gauge, which has @Version',
      'Logs.record: @PostgrestInsert merges into Log, which has @CreatedDate',
    ]) {
      expect(errors, contains(problem));
    }
  });
}
