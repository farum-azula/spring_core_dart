@Tags(['supabase'])
library;

// dart run spring_boot_starter_supabase:migrations: the SQL of the
// features the application's configuration switches on (compared with the
// golden files of test/migrations/), statements that run again without
// harm, the checks of the values it writes into SQL, and the files: one
// when the configuration changed, none when it did not, always after the
// newest migration of the directory; the profiles and the environment
// read as the running application reads them.
import 'dart:io';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show MapPropertySource, StandardEnvironment;
import 'package:spring_boot_starter_supabase/migrations.dart';
import 'package:test/test.dart';

import 'stores_support.dart' show shipped, shippedFile;

StandardEnvironment _config(Map<String, Object> properties) =>
    StandardEnvironment(systemEnvironment: const {})
      ..propertySources.addFirst(MapPropertySource('test', properties));

const _locks = {
  'spring.task.scheduling.lock.enabled': 'true',
  'spring.task.scheduling.lock.registry': 'supabase',
};

const _sessions = {
  'spring.ai.session.enabled': 'true',
  'spring.ai.session.repository.supabase.enabled': 'true',
};

const _vectors = {
  'spring.ai.vectorstore.supabase.enabled': 'true',
  'spring.ai.vectorstore.supabase.dimensions': '1536',
};

final _now = DateTime.utc(2026, 12, 16, 12, 30, 15);

SupabaseMigration _migration(Map<String, Object> properties) =>
    SupabaseMigration.of(_config(properties)) ??
    fail('No migration of $properties');

void _golden(SupabaseMigration migration, String name) {
  final path = 'test/migrations/$name';
  final file = shippedFile(path);
  if (Platform.environment['SPRING_UPDATE_GOLDEN_FILES'] == 'true') {
    file
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(migration.sql);
  }
  expect(migration.sql, file.readAsStringSync(), reason: path);
}

void main() {
  group('the SQL', () {
    test('the locks: their table, the two functions on the clock of the '
        'database, row-level security and the service role alone', () {
      final migration = _migration(_locks);
      expect(migration.features, ['lock_registry']);
      _golden(migration, 'lock_registry.sql');
    });

    test('the sessions: their two tables and indexes, and the expired ones '
        'deleted by pg_cron', () {
      final migration = _migration(_sessions);
      expect(migration.features, ['ai_sessions']);
      _golden(migration, 'ai_sessions.sql');
    });

    test('the vector store of 1536 dimensions: the extension, the table, '
        'its HNSW index and its search function', () {
      final migration = _migration(_vectors);
      expect(migration.features, ['vector_store']);
      _golden(migration, 'vector_store.sql');
    });

    test('all of them, in another schema, with other tables and no '
        'cleanup', () {
      final migration = _migration({
        ..._locks,
        ..._sessions,
        ..._vectors,
        'spring.supabase.db.schema': 'app',
        'spring.supabase.lock-registry.table': 'job_locks',
        'spring.ai.vectorstore.supabase.table': 'articles',
        'spring.ai.vectorstore.supabase.dimensions': '768',
        'spring.ai.vectorstore.supabase.extension-schema': 'vectors',
        'spring.ai.session.repository.supabase.cleanup-cron': '-',
      });
      expect(migration.features, [
        'lock_registry',
        'ai_sessions',
        'vector_store',
      ]);
      expect(migration.name, 'spring_lock_registry_ai_sessions_vector_store');
      _golden(migration, 'all.sql');
    });

    test('nothing switched on: no migration', () {
      expect(SupabaseMigration.of(_config(const {})), isNull);
      expect(
        SupabaseMigration.of(
          _config({
            'spring.task.scheduling.lock.enabled': 'true',
            'spring.task.scheduling.lock.registry': 'jdbc',
            'spring.ai.session.repository.supabase.enabled': 'true',
            'spring.ai.vectorstore.supabase.dimensions': '3',
          }),
        ),
        isNull,
      );
    });

    test('the names of the properties are relaxed, as the application binds '
        'them', () {
      final migration = SupabaseMigration.of(
        StandardEnvironment(
          systemEnvironment: const {
            'SPRING_TASK_SCHEDULING_LOCK_ENABLED': 'true',
            'SPRING_TASK_SCHEDULING_LOCK_REGISTRY': 'supabase',
            'SPRING_SUPABASE_LOCKREGISTRY_TABLE': 'job_locks',
          },
        ),
      );
      expect(migration?.sql, contains('public.job_locks'));
    });

    test('a vector store without dimensions, or with more than 2000: refused '
        'naming spring.ai.vectorstore.supabase.dimensions', () {
      for (final dimensions in [null, '0', '2001', 'many']) {
        expect(
          () => SupabaseMigration.of(
            _config({
              'spring.ai.vectorstore.supabase.enabled': 'true',
              'spring.ai.vectorstore.supabase.dimensions': ?dimensions,
            }),
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => '${e.message}',
              'message',
              contains('spring.ai.vectorstore.supabase.dimensions'),
            ),
          ),
          reason: dimensions,
        );
      }
    });

    test('a name that is no SQL name is refused naming its property', () {
      for (final (property, value) in [
        ('spring.supabase.lock-registry.table', 'locks; drop table x'),
        ('spring.supabase.db.schema', 'Public'),
        ('spring.ai.vectorstore.supabase.table', '"x"'),
        ('spring.ai.vectorstore.supabase.extension-schema', 'a-b'),
      ]) {
        expect(
          () => SupabaseMigration.of(
            _config({..._locks, ..._vectors, property: value}),
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => '${e.message}',
              'message',
              contains(property),
            ),
          ),
          reason: property,
        );
      }
    });

    test('a cleanup schedule that is no cron schedule is refused', () {
      for (final cron in ["0 * * * *'; drop table x; --", '* * *', 'often']) {
        expect(
          () => SupabaseMigration.of(
            _config({
              ..._sessions,
              'spring.ai.session.repository.supabase.cleanup-cron': cron,
            }),
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => '${e.message}',
              'message',
              contains('spring.ai.session.repository.supabase.cleanup-cron'),
            ),
          ),
          reason: cron,
        );
      }
      expect(
        _migration({
          ..._sessions,
          'spring.ai.session.repository.supabase.cleanup-cron': '30 seconds',
        }).sql,
        contains("'30 seconds'"),
      );
    });

    test('every statement runs again without harm', () {
      final sql = _migration({..._locks, ..._sessions, ..._vectors}).sql;
      final statements = _statements(sql);
      expect(statements, isNotEmpty);
      for (final statement in statements) {
        expect(
          statement,
          anyOf([
            startsWith('create table if not exists '),
            startsWith('create index if not exists '),
            startsWith('create unique index if not exists '),
            startsWith('create extension if not exists '),
            startsWith('create schema if not exists '),
            startsWith('create or replace function '),
            startsWith('alter table '),
            startsWith('revoke '),
            startsWith('grant '),
            startsWith('select cron.schedule('),
            startsWith('do '),
          ]),
          reason: statement,
        );
        expect(statement, isNot(contains('drop table')), reason: statement);
      }
      for (final alter in statements.where((s) => s.startsWith('alter '))) {
        expect(
          alter,
          anyOf(
            endsWith(' enable row level security;'),
            contains(' add column if not exists '),
          ),
          reason: alter,
        );
      }
    });

    test('a comment says why before each part', () {
      final sql = _migration({..._locks, ..._sessions, ..._vectors}).sql;
      expect(sql, startsWith(SupabaseMigration.header));
      for (final word in ['row-level security', 'service_role', 'pg_cron']) {
        expect(
          sql.split('\n').where((l) => l.startsWith('--')).join('\n'),
          contains(word),
        );
      }
    });
  });

  group('the files', () {
    late Directory output;

    setUp(() {
      output = Directory.systemTemp.createTempSync('spring_migrations_');
    });

    tearDown(() => output.deleteSync(recursive: true));

    List<String> names() =>
        [for (final file in output.listSync()) file.uri.pathSegments.last]
          ..sort();

    test('the first run writes <time>_spring_<features>.sql', () {
      final file = writeMigration(
        _migration(_locks),
        output,
        now: _now,
      );
      expect(names(), ['20261216123015_spring_lock_registry.sql']);
      expect(file?.readAsStringSync(), _migration(_locks).sql);
    });

    test('the same configuration again: no file', () {
      writeMigration(_migration(_locks), output, now: _now);
      expect(
        writeMigration(
          _migration(_locks),
          output,
          now: _now.add(const Duration(days: 1)),
        ),
        isNull,
      );
      expect(names(), hasLength(1));
    });

    test('a changed configuration: a new file after the newest migration of '
        'the directory, whoever wrote it', () {
      writeMigration(_migration(_locks), output, now: _now);
      File('${output.path}/20270101000000_orders.sql').writeAsStringSync(
        'create table if not exists orders (id bigint primary key);\n',
      );
      final file = writeMigration(
        _migration({..._locks, ..._sessions}),
        output,
        now: _now.add(const Duration(minutes: 1)),
      );
      expect(
        file?.uri.pathSegments.last,
        '20270101000001_spring_lock_registry_ai_sessions.sql',
      );
      expect(
        writeMigration(
          _migration({..._locks, ..._sessions}),
          output,
          now: _now.add(const Duration(days: 30)),
        ),
        isNull,
      );
    });

    test('back to an earlier configuration: a new file, as the newest one '
        'says otherwise', () {
      writeMigration(_migration(_locks), output, now: _now);
      writeMigration(
        _migration({..._locks, ..._sessions}),
        output,
        now: _now.add(const Duration(minutes: 1)),
      );
      final file = writeMigration(
        _migration(_locks),
        output,
        now: _now.add(const Duration(minutes: 2)),
      );
      expect(file, isNotNull);
      expect(names(), hasLength(3));
    });
  });

  group('the command', () {
    late Directory application;
    late StringBuffer out;

    setUp(() {
      application = Directory.systemTemp.createTempSync('spring_app_');
      Directory('${application.path}/lib/resources')
          .createSync(recursive: true);
      out = StringBuffer();
    });

    tearDown(() => application.deleteSync(recursive: true));

    void resource(String name, String content) => File(
      '${application.path}/lib/resources/$name',
    ).writeAsStringSync(content);

    Future<int> run(
      List<String> args, {
      Map<String, String> environment = const {},
    }) => runMigrationsCommand(
      args,
      application: application,
      environment: environment,
      now: () => _now,
      out: out,
    );

    List<String> written() {
      final directory = Directory('${application.path}/supabase/migrations');
      return directory.existsSync()
          ? [for (final f in directory.listSync()) f.uri.pathSegments.last]
          : const [];
    }

    test('the profiles named on the command line are read as the running '
        "application's", () async {
      resource('application.yml', '''
spring:
  task:
    scheduling:
      lock:
        enabled: true
        registry: memory
''');
      resource('application-prod.yml', '''
spring:
  task:
    scheduling:
      lock:
        registry: supabase
''');
      expect(await run(['--output', 'supabase/migrations']), 0);
      expect(written(), isEmpty);
      expect('$out', contains('nothing to write'));
      expect(
        await run(['--output', 'supabase/migrations', '--profiles', 'prod']),
        0,
      );
      expect(written(), ['20261216123015_spring_lock_registry.sql']);
      expect('$out', contains('20261216123015_spring_lock_registry.sql'));
    });

    test("an imported file and a placeholder of the deploy job's "
        'environment are read', () async {
      resource('application.yml', '''
spring:
  config:
    import: ai.yml
''');
      resource('ai.yml', r'''
spring:
  ai:
    vectorstore:
      supabase:
        enabled: true
        dimensions: ${EMBEDDING_DIMENSIONS:1536}
''');
      expect(
        await run(
          ['--output=supabase/migrations'],
          environment: const {'EMBEDDING_DIMENSIONS': '768'},
        ),
        0,
      );
      final file = File(
        '${application.path}/supabase/migrations/${written().single}',
      );
      expect(file.readAsStringSync(), contains('extensions.vector(768)'));
    });

    test('a value the SQL cannot hold: the command fails naming it', () async {
      resource('application.yml', '''
spring:
  ai:
    vectorstore:
      supabase:
        enabled: true
''');
      expect(await run(['--output', 'supabase/migrations']), isNot(0));
      expect('$out', contains('spring.ai.vectorstore.supabase.dimensions'));
      expect(written(), isEmpty);
    });

    test('without --output, or with an unknown option: the usage', () async {
      expect(await run(const []), 64);
      expect('$out', contains('--output'));
      expect(await run(['--output', 'x', '--force']), 64);
      expect('$out', contains('Unknown option'));
    });
  });

  test('the command is a binary of the package', () {
    expect(shipped('bin/migrations.dart'), contains('runMigrationsCommand'));
  });
}

/// The statements of [sql], their comments left out, in small letters,
/// spaces squeezed.
List<String> _statements(String sql) {
  final code = [
    for (final line in sql.split('\n'))
      if (!line.trimLeft().startsWith('--')) line,
  ].join('\n');
  final statements = <String>[];
  final current = StringBuffer();
  var inDollar = false;
  for (final line in code.split('\n')) {
    current.writeln(line);
    inDollar ^= RegExp(r'\$\$').allMatches(line).length.isOdd;
    if (!inDollar && line.trimRight().endsWith(';')) {
      statements.add(
        '$current'.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase(),
      );
      current.clear();
    }
  }
  return statements;
}
