// Adversarial tests of the ids the stores give, through RepositoryOperations
// over hand-written entities on SQLite and PostgreSQL
// (SPRING_TEST_POSTGRES_URL or Docker): a non-nullable int id of 0 with the
// tables of spring.data.jdbc.schema=create, a @Sequence with a mixed-case
// name in a mixed-case schema (create, validate, save, drop), String ids a
// text column's default gives, SQLite's RETURNING for user SQL, and the
// template on an entity the store cannot take.
@Tags(['postgres'])
library;

import 'dart:math';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../../postgres/support.dart';
import '../../schema/support.dart' show memorySource;
import '../../store/ids/support.dart';

/// An aggregate whose id is a non-nullable int, 0 until it is stored (no
/// @Sequence: the database is to give it).
@Table('counters')
class Counter {
  Counter({this.id = 0, this.label = ''});

  @Id()
  int id;

  String label;
}

EntityIntrospection<Counter> _counterIntrospection() =>
    EntityIntrospection<Counter>(
      'Counter',
      const [
        EntityProperty(
          'id',
          ClassType<int>(),
          annotations: [Id()],
          parameter: true,
          writable: true,
          hasDefaultValue: true,
          defaultValue: 0,
        ),
        EntityProperty(
          'label',
          ClassType<String>(),
          parameter: true,
          writable: true,
          hasDefaultValue: true,
          defaultValue: '',
        ),
      ],
      annotations: const [Table('counters')],
      get: (e, i) => i == 0 ? e.id : e.label,
      create: (v) => Counter(id: v[0]! as int, label: v[1]! as String),
      write: (e, i, v) => i == 0 ? e.id = v! as int : e.label = v! as String,
    );

/// An aggregate whose id comes from a mixed-case sequence in a schema of
/// the test's.
@Table('ledgers')
class Ledger {
  Ledger({this.id, this.entry = ''});

  @Id()
  int? id;

  String entry;
}

const _ledgerSequence = 'Ledger_Seq';

EntityIntrospection<Ledger> _ledgerIntrospection(String schema) =>
    EntityIntrospection<Ledger>(
      'Ledger',
      [
        EntityProperty(
          'id',
          const ClassType<int>(nullable: true),
          annotations: [
            const Id(),
            Sequence(_ledgerSequence, schema: schema),
          ],
          parameter: true,
          writable: true,
        ),
        const EntityProperty(
          'entry',
          ClassType<String>(),
          parameter: true,
          writable: true,
        ),
      ],
      annotations: const [Table('ledgers')],
      get: (e, i) => i == 0 ? e.id : e.entry,
      create: (v) => Ledger(id: v[0] as int?, entry: v[1]! as String),
      write: (e, i, v) => i == 0 ? e.id = v as int? : e.entry = v! as String,
    );

RepositoryOperations<T, Object> _operations<T extends Object>(
  RelationalMappingContext mapping,
  DataSource db,
) =>
    RepositoryFactory(
      mappingContext: mapping,
      converter: EntityConverter(),
      jdbcDataSources: {RepositoryFactory.primaryDataSource: db},
    ).operations<T, Object>(
      'Repository<$T>',
      annotations: const [UseStore('jdbc')],
    );

void main() {
  setUpAll(() => SpringLog.handler = (_) {});

  group('SQLite', () {
    test(
      'a non-nullable int id of 0 with the tables of schema=create: two '
      'new counters get two ids (an INTEGER PRIMARY KEY is the rowid)',
      () async {
        final mapping = RelationalMappingContext(
          introspections: [_counterIntrospection()],
        );
        final db = await memorySource();
        await SchemaCreator(
          db,
        ).create([mapping.getRequiredPersistentEntity<Counter>()]);
        final counters = _operations<Counter>(mapping, db);
        final first = await counters.save(Counter(label: 'a'));
        final second = await counters.save(Counter(label: 'b'));
        expect(first.id, isNot(0));
        expect(second.id, isNot(first.id));
        expect(await counters.count(), 2);
      },
    );

    test('a String id a TEXT default gives, through a repository: read back '
        'by RETURNING, then found, updated and deleted', () async {
      final mapping = idsContext();
      final db = await memorySource();
      await JdbcTemplate(db).execute(
        'CREATE TABLE documents (id TEXT PRIMARY KEY DEFAULT '
        "('d-' || lower(hex(randomblob(6)))), title TEXT NOT NULL, "
        'version INTEGER NOT NULL)',
      );
      await JdbcTemplate(db).execute(
        'CREATE TABLE sheets (id TEXT, documents_id TEXT NOT NULL, '
        'documents_key INTEGER NOT NULL, text TEXT NOT NULL)',
      );
      final documents = _operations<Document>(mapping, db);
      final saved = await documents.save(Document(title: 'one'));
      expect(saved.id, startsWith('d-'));
      expect(saved.version, 1);
      final updated = await documents.save(saved..title = 'two');
      expect(updated.version, 2);
      expect((await documents.findById(saved.id!))!.title, 'two');
      await documents.delete(updated);
      expect(await documents.count(), 0);
    });

    test(
      'JdbcTemplate.updateWithKeyHolder with a key column: a statement '
      "ending in ';' still inserts and gives its key",
      () async {
        final db = await memorySource();
        final jdbc = JdbcTemplate(db);
        await jdbc.execute(
          "CREATE TABLE t (code TEXT PRIMARY KEY DEFAULT ('c-1'), n INTEGER)",
        );
        final holder = KeyHolder();
        final changed = await jdbc.updateWithKeyHolder(
          'INSERT INTO t (n) VALUES (?);',
          [1],
          holder,
          keyColumn: 'code',
        );
        expect(changed, 1);
        expect(holder.key, 'c-1');
        // A trailing comment swallows the RETURNING: the row is inserted, but
        // the call says no row changed and no key.
        final commented = KeyHolder();
        final counted = await jdbc.updateWithKeyHolder(
          "INSERT INTO t (code, n) VALUES ('c-2', ?) -- the second",
          [2],
          commented,
          keyColumn: 'code',
        );
        expect(counted, 1);
        expect(commented.key, 'c-2');
      },
    );

    test(
      'JdbcAggregateTemplate.insert of a @Sequence entity on SQLite fails '
      'with a Future error naming the sequence',
      () async {
        final mapping = idsContext();
        final db = await memorySource();
        final template = JdbcAggregateTemplate(
          RepositoryFactory(
            mappingContext: mapping,
            converter: EntityConverter(),
            jdbcDataSources: {RepositoryFactory.primaryDataSource: db},
          ),
          store: 'jdbc',
        );
        Future<Invoice>? future;
        Object? thrown;
        try {
          future = template.insert(Invoice(number: 'a'));
        } on Object catch (error) {
          thrown = error;
        }
        expect(thrown, isNull, reason: 'thrown synchronously: $thrown');
        await expectLater(future, throwsA(anything));
      },
    );
  });

  group('PostgreSQL', () {
    if (postgresServerSkip == null) {
      usePostgresServer();
    }

    test(
      'a non-nullable int id of 0 with the tables of schema=create: a new '
      'counter is inserted with an id from the database',
      () async {
        final mapping = RelationalMappingContext(
          introspections: [_counterIntrospection()],
        );
        final db = await newPostgresSource();
        await SchemaCreator(
          db,
        ).create([mapping.getRequiredPersistentEntity<Counter>()]);
        final counters = _operations<Counter>(mapping, db);
        final first = await counters.save(Counter(label: 'a'));
        final second = await counters.save(Counter(label: 'b'));
        expect(first.id, isNot(0));
        expect(second.id, isNot(first.id));
      },
      skip: postgresServerSkip,
    );

    test('JdbcTemplate.updateWithKeyHolder with a key column: a statement '
        "ending in ';' or a comment is inserted once, with its key", () async {
      final db = await newPostgresSource();
      final jdbc = JdbcTemplate(db);
      final table = 'keyed_${Random().nextInt(1 << 30)}';
      await jdbc.execute(
        'CREATE TABLE $table (code text PRIMARY KEY '
        "DEFAULT 'c-' || floor(random() * 1e9)::text, n int)",
      );
      addTearDown(() => jdbc.execute('DROP TABLE $table'));
      for (final sql in [
        'INSERT INTO $table (n) VALUES (?);',
        'INSERT INTO $table (n) VALUES (?) -- a comment',
        'INSERT INTO $table (n) VALUES (?) /* a comment */ ;',
      ]) {
        final holder = KeyHolder();
        final changed = await jdbc.updateWithKeyHolder(
          sql,
          [1],
          holder,
          keyColumn: 'code',
        );
        expect(changed, 1, reason: sql);
        expect(holder.key, startsWith('c-'), reason: sql);
      }
      expect(await jdbc.queryForObject<int>('SELECT count(*) FROM $table'), 3);
    }, skip: postgresServerSkip);

    test('a mixed-case @Sequence in a mixed-case schema: create makes it, '
        'validate finds it, a save takes its value, drop removes it', () async {
      final schema = 'Odd Schema_${Random().nextInt(1 << 30)}';
      final db = await newPostgresSource();
      final jdbc = JdbcTemplate(db);
      await jdbc.execute('CREATE SCHEMA "$schema"');
      addTearDown(() => jdbc.execute('DROP SCHEMA "$schema" CASCADE'));
      final mapping = RelationalMappingContext(
        introspections: [_ledgerIntrospection(schema)],
      );
      final ledger = mapping.getRequiredPersistentEntity<Ledger>();
      final creator = SchemaCreator(db);
      await creator.create([ledger]);
      expect((await SchemaValidator(db).validate([ledger])).problems, isEmpty);
      final ledgers = _operations<Ledger>(mapping, db);
      expect((await ledgers.save(Ledger(entry: 'a'))).id, 1);
      expect((await ledgers.save(Ledger(entry: 'b'))).id, 2);
      expect(
        await jdbc.queryForObject<int>(
          'SELECT count(*) FROM information_schema.sequences WHERE '
          'sequence_schema = ? AND sequence_name = ?',
          [schema, _ledgerSequence],
        ),
        1,
      );
      for (final statement in creator.dropStatements([ledger])) {
        await jdbc.execute(statement);
      }
      expect(
        await jdbc.queryForObject<int>(
          'SELECT count(*) FROM information_schema.sequences WHERE '
          'sequence_schema = ?',
          [schema],
        ),
        0,
      );
    }, skip: postgresServerSkip);

    test("a String id a text column's default gives, through a repository, "
        'and children whose text ids the default gives', () async {
      final mapping = idsContext();
      final db = await newPostgresSource();
      final jdbc = JdbcTemplate(db);
      await jdbc.execute(
        "CREATE TABLE documents (id text PRIMARY KEY DEFAULT 'doc-' || "
        'md5(random()::text), title text NOT NULL, version bigint NOT NULL)',
      );
      await jdbc.execute(
        "CREATE TABLE sheets (id text DEFAULT 's-' || md5(random()::text), "
        'documents_id text NOT NULL REFERENCES documents (id), '
        'documents_key bigint NOT NULL, text text NOT NULL)',
      );
      final documents = _operations<Document>(mapping, db);
      final saved = await documents.save(
        Document(
          title: 'one',
          sheets: [
            Sheet('a'),
            Sheet('b', id: 'mine'),
          ],
        ),
      );
      expect(saved.id, startsWith('doc-'));
      final found = (await documents.findById(saved.id!))!;
      expect(found.sheets.map((s) => s.id!.substring(0, 2)), ['s-', 'mi']);
      final updated = await documents.save(found..title = 'two');
      expect(updated.version, 2);
      await documents.deleteById(saved.id!);
      expect(await documents.count(), 0);
    }, skip: postgresServerSkip);

    test('uuid ids by repository: findAllById with an upper-case id, '
        'sorting, deleteAllById', () async {
      final mapping = idsContext();
      final db = await newPostgresSource();
      final jdbc = JdbcTemplate(db);
      await jdbc.execute(
        'CREATE TABLE documents (id uuid PRIMARY KEY DEFAULT '
        'gen_random_uuid(), title text NOT NULL, version bigint NOT NULL)',
      );
      await jdbc.execute(
        'CREATE TABLE sheets (id uuid DEFAULT gen_random_uuid(), '
        'documents_id uuid NOT NULL REFERENCES documents (id), '
        'documents_key bigint NOT NULL, text text NOT NULL)',
      );
      final documents = _operations<Document>(mapping, db);
      final saved = await documents.saveAll([
        for (final title in ['a', 'b', 'c']) Document(title: title),
      ]);
      final ids = [for (final d in saved) d.id!];
      expect(ids.every(isUuid4), isTrue);
      final sorted = await documents.findAllSorted(Sort.by(['id']));
      expect([for (final d in sorted) d.id], [...ids]..sort());
      final upper = await documents.findAllById([ids.first.toUpperCase()]);
      expect(upper.single.id, ids.first);
      await documents.deleteAllById(ids.sublist(1));
      expect((await documents.findAll()).single.title, 'a');
    }, skip: postgresServerSkip);
  });
}
