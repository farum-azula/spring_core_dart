@Tags(['postgres'])
library;

// The ids PostgreSQL gives, against a real server (SPRING_TEST_POSTGRES_URL,
// or a container): the values of sequences (@Sequence) and the schema that
// checks or creates them, and String ids in `uuid` columns that the
// column's default gives, read back and used to find, update and delete.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../store/ids/support.dart';
import 'support.dart';

void main() => group('PostgreSQL', () {
  usePostgresServer();
  _tests();
}, skip: postgresServerSkip);

Criteria _where(String property, PartType type, List<Object?> arguments) =>
    Criteria([
      OrPart([Part(property, type)]),
    ], arguments);

void _tests() {
  late RelationalMappingContext mapping;
  late PersistentEntity<Invoice> invoice;
  late PersistentEntity<Receipt> receipt;
  late PersistentEntity<Voucher> voucher;
  late PersistentEntity<Document> document;
  late PooledDataSource db;
  late JdbcDataStore store;
  late JdbcTemplate jdbc;

  setUpAll(() => SpringLog.handler = (_) {});

  setUp(() async {
    mapping = idsContext();
    invoice = mapping.getRequiredPersistentEntity<Invoice>();
    receipt = mapping.getRequiredPersistentEntity<Receipt>();
    voucher = mapping.getRequiredPersistentEntity<Voucher>();
    document = mapping.getRequiredPersistentEntity<Document>();
    db = await newPostgresSource();
    store = JdbcDataStore(dataSource: db, converter: EntityConverter());
    jdbc = JdbcTemplate(db);
  });

  Future<void> execute(String sql) => jdbc.execute(sql).then((_) {});

  Future<int> count(String sql) => jdbc.queryForObject<int>(sql);

  group('sequences', () {
    test('the store has them', () {
      expect(store.capabilities.sequences, isTrue);
    });

    test('count from the start, shared by the entities naming one', () async {
      await execute('CREATE SEQUENCE invoice_seq');
      final shared = invoice.idProperty!.sequence!;
      expect(await store.nextSequenceValue(shared), 1);
      expect(await store.nextSequenceValue(receipt.idProperty!.sequence!), 2);
      expect(await store.nextSequenceValue(shared), 3);
    });

    test('of another schema, by its schema', () async {
      final other = await newSchema();
      await execute('CREATE SEQUENCE "$other"."counter" START 100');
      expect(
        await store.nextSequenceValue(Sequence('counter', schema: other)),
        100,
      );
      expect(
        store.nextSequenceValue(const Sequence('counter')),
        throwsA(isA<BadSqlGrammarException>()),
      );
    });

    test('with odd names: quoted, case kept, quotes escaped', () async {
      await execute('CREATE SEQUENCE "voucher ""seq\'s ?" START 7');
      await execute('CREATE SEQUENCE "Mixed_Case"');
      expect(await store.nextSequenceValue(voucher.idProperty!.sequence!), 7);
      expect(await store.nextSequenceValue(const Sequence('Mixed_Case')), 1);
      expect(
        store.nextSequenceValue(const Sequence('mixed_case')),
        throwsA(isA<BadSqlGrammarException>()),
      );
    });

    test('a missing one is a BadSqlGrammarException with the SQL', () {
      expect(
        store.nextSequenceValue(const Sequence('nope')),
        throwsA(
          isA<BadSqlGrammarException>().having(
            (e) => e.sql,
            'sql',
            '''SELECT nextval('"nope"')''',
          ),
        ),
      );
    });

    test('a value taken is not given back by a rollback, and is read in '
        'the transaction', () async {
      await execute('CREATE SEQUENCE invoice_seq');
      const sequence = Sequence(invoiceSequence);
      // One connection in the pool: a read outside the transaction would
      // wait for it, and time out.
      await TransactionTemplate(store.transactionManager).execute((
        status,
      ) async {
        expect(await store.nextSequenceValue(sequence), 1);
        expect(await store.nextSequenceValue(sequence), 2);
        status.setRollbackOnly();
      });
      expect(await store.nextSequenceValue(sequence), 3);
    });

    test('in a read-only transaction it is refused', () async {
      await execute('CREATE SEQUENCE invoice_seq');
      await expectLater(
        TransactionTemplate(
          store.transactionManager,
          const TransactionDefinition(readOnly: true),
        ).execute(
          (_) => store.nextSequenceValue(const Sequence(invoiceSequence)),
        ),
        throwsA(isA<InvalidDataAccessResourceUsageException>()),
      );
    });

    test(
      'an entity is inserted with the value taken, or with its own id',
      () async {
        await execute('CREATE SEQUENCE invoice_seq');
        await execute(
          'CREATE TABLE invoices (id bigint PRIMARY KEY, number text NOT NULL)',
        );
        final value = await store.nextSequenceValue(
          invoice.idProperty!.sequence!,
        );
        final taken = await store.insert(
          invoice,
          Invoice(id: value, number: 'a'),
        );
        final own = await store.insert(invoice, Invoice(id: 500, number: 'b'));
        expect([taken.id, own.id], [1, 500]);
        expect((await store.findById(invoice, 500))!.number, 'b');
      },
    );
  });

  group('the schema of sequences', () {
    Future<void> tables() async {
      await execute(
        'CREATE TABLE invoices (id bigint PRIMARY KEY, number text NOT NULL)',
      );
      await execute(
        'CREATE TABLE receipts (id bigint PRIMARY KEY, number text NOT NULL)',
      );
    }

    test(
      'validate names the missing sequence and the ids that use it',
      () async {
        await tables();
        final report = await SchemaValidator(db).validate([invoice, receipt]);
        expect(
          report.problems.single,
          'Missing sequence "invoice_seq" for Invoice.id, Receipt.id '
          '(@Sequence): expected a sequence named "invoice_seq" that the '
          'user may use, found none (create it: CREATE SEQUENCE IF NOT '
          'EXISTS "invoice_seq")',
        );
        expect(report.problems, hasLength(1));
        await expectLater(
          DatabaseInitializer(db, entities: [invoice]).initialize(),
          throwsA(isA<SchemaValidationException>()),
        );
      },
    );

    test('validate accepts the sequence, an odd name and another schema '
        'too', () async {
      await tables();
      await execute('CREATE SEQUENCE invoice_seq');
      await execute(
        'CREATE TABLE vouchers (id bigint PRIMARY KEY, code text NOT NULL)',
      );
      await execute('CREATE SEQUENCE "voucher ""seq\'s ?"');
      final report = await SchemaValidator(
        db,
      ).validate([invoice, receipt, voucher]);
      expect(report.problems, isEmpty);
      // A sequence of the same name in another schema is not this one.
      final other = await newSchema();
      await execute('DROP SEQUENCE invoice_seq');
      await execute('CREATE SEQUENCE "$other"."invoice_seq"');
      expect(
        (await SchemaValidator(db).validate([invoice])).problems.single,
        startsWith('Missing sequence "invoice_seq"'),
      );
    });

    test('create makes the sequences, and the ids plain keys', () async {
      final creator = SchemaCreator(db);
      await creator.create([invoice, receipt, voucher]);
      await creator.create([invoice, receipt, voucher]);
      expect(
        await count(
          'SELECT count(*) FROM information_schema.sequences '
          'WHERE sequence_schema = current_schema()',
        ),
        2,
      );
      expect(
        await jdbc.queryForObject<String>(
          'SELECT is_identity FROM information_schema.columns WHERE '
          "table_schema = current_schema() AND table_name = 'invoices' AND "
          "column_name = 'id'",
        ),
        'NO',
      );
      expect(
        (await SchemaValidator(
          db,
        ).validate([invoice, receipt, voucher])).problems,
        isEmpty,
      );
      expect(await store.nextSequenceValue(voucher.idProperty!.sequence!), 1);
    });

    test('create-drop drops them when the context closes', () async {
      final initializer = DatabaseInitializer(
        db,
        settings: const DatabaseInitSettings(schema: SchemaMode.createDrop),
        entities: [invoice, receipt, voucher],
      );
      await initializer.initialize();
      expect(
        await count(
          'SELECT count(*) FROM information_schema.sequences '
          'WHERE sequence_schema = current_schema()',
        ),
        2,
      );
      await initializer.close();
      expect(
        await count(
          'SELECT count(*) FROM information_schema.sequences '
          'WHERE sequence_schema = current_schema()',
        ),
        0,
      );
      expect(
        await count(
          'SELECT count(*) FROM information_schema.tables '
          'WHERE table_schema = current_schema()',
        ),
        0,
      );
    });
  });

  group('String ids in uuid columns', () {
    Future<void> tables({bool defaults = true}) async {
      final generated = defaults ? ' DEFAULT gen_random_uuid()' : '';
      await execute(
        'CREATE TABLE documents (id uuid PRIMARY KEY$generated, title text '
        'NOT NULL, version bigint NOT NULL)',
      );
      await execute(
        'CREATE TABLE sheets (id uuid$generated, documents_id uuid NOT NULL '
        'REFERENCES documents (id), documents_key bigint NOT NULL, text text '
        'NOT NULL)',
      );
    }

    test('a null one is given by the default and read back', () async {
      await tables();
      final saved = await store.insert(
        document,
        Document(title: 'one', sheets: [Sheet('s1'), Sheet('s2')]),
      );
      expect(isUuid4(saved.id), isTrue, reason: saved.id);
      expect(saved.version, 1);
      final found = (await store.findById(document, saved.id!))!;
      expect(found.id, saved.id);
      expect(found.title, 'one');
      expect(found.sheets.map((s) => s.text), ['s1', 's2']);
      expect(found.sheets.every((s) => isUuid4(s.id)), isTrue);
      expect(
        await jdbc.queryForObject<String>(
          'SELECT documents_id::text FROM sheets LIMIT 1',
        ),
        saved.id,
      );
    });

    test('one given is kept', () async {
      await tables();
      const id = '7f1c6a3e-2b4d-4c8e-9a10-3d5e6f708192';
      final saved = await store.insert(document, Document(title: 'a', id: id));
      expect(saved.id, id);
      expect((await store.findById(document, id))!.title, 'a');
      await expectLater(
        store.insert(document, Document(title: 'b', id: id)),
        throwsA(isA<DuplicateKeyException>()),
      );
    });

    test('find, update and delete by it', () async {
      await tables();
      final a = await store.insert(document, Document(title: 'a'));
      final b = await store.insert(
        document,
        Document(title: 'b', sheets: [Sheet('b1')]),
      );
      final c = await store.insert(document, Document(title: 'c'));
      final all = await store.findAllById(document, [a.id!, c.id!]);
      expect(all.map((d) => d.title).toSet(), {'a', 'c'});
      final updated = await store.update(
        document,
        b
          ..title = 'b2'
          ..sheets = [Sheet('b2'), Sheet('b3')],
      );
      expect(updated.version, 2);
      final found = (await store.findById(document, b.id!))!;
      expect(found.title, 'b2');
      expect(found.sheets.map((s) => s.text), ['b2', 'b3']);
      // An update with an old version is refused.
      await expectLater(
        store.update(document, Document(title: 'x', id: b.id, version: 1)),
        throwsA(isA<OptimisticLockingFailureException>()),
      );
      expect(await store.deleteById(document, b.id!, expectedVersion: 2), true);
      expect(await store.findById(document, b.id!), isNull);
      expect(await count('SELECT count(*) FROM sheets'), 0);
      expect(await store.deleteById(document, b.id!), isFalse);
    });

    test('derived queries compare it', () async {
      await tables();
      final ids = [
        for (final title in ['a', 'b', 'c'])
          (await store.insert(document, Document(title: title))).id!,
      ];
      Future<Set<String>> titles(Criteria criteria) async => {
        for (final d in await store.find(document, criteria: criteria)) d.title,
      };
      expect(await titles(_where('id', PartType.simpleProperty, [ids[1]])), {
        'b',
      });
      expect(
        await titles(_where('id', PartType.negatingSimpleProperty, [ids[1]])),
        {'a', 'c'},
      );
      expect(
        await titles(
          _where('id', PartType.in_, [
            [ids[0], ids[2]],
          ]),
        ),
        {'a', 'c'},
      );
      expect(
        await titles(
          _where('id', PartType.notIn, [
            [ids[0], ids[2]],
          ]),
        ),
        {'b'},
      );
      final sorted = [...ids]..sort();
      expect(
        await titles(_where('id', PartType.greaterThan, [sorted.first])),
        hasLength(2),
      );
      expect(
        await store.count(
          document,
          criteria: _where('id', PartType.simpleProperty, [ids[0]]),
        ),
        1,
      );
      expect(
        await store.exists(
          document,
          criteria: _where('id', PartType.simpleProperty, [ids[2]]),
        ),
        isTrue,
      );
      expect(
        await store.deleteWhere(
          document,
          criteria: _where('id', PartType.in_, [
            [ids[0], ids[1]],
          ]),
        ),
        2,
      );
      final returned = await store.deleteWhereAndReturn(
        document,
        criteria: _where('id', PartType.simpleProperty, [ids[2]]),
      );
      expect(returned.single.id, ids[2]);
      expect(await store.count(document), 0);
    });

    test('a text that is no uuid is refused without its value', () async {
      await tables();
      await expectLater(
        store.findById(document, 'not-a-uuid'),
        throwsA(
          isA<DataIntegrityViolationException>().having(
            (e) => e.message,
            'message',
            isNot(contains('not-a-uuid')),
          ),
        ),
      );
    });

    test('a column without a default refuses a null one', () async {
      await tables(defaults: false);
      await expectLater(
        store.insert(document, Document(title: 'a')),
        throwsA(isA<DataIntegrityViolationException>()),
      );
      expect(await count('SELECT count(*) FROM documents'), 0);
    });

    test('validate accepts a uuid column for a String property', () async {
      await tables();
      final report = await SchemaValidator(db).validate([document]);
      expect(report.problems, isEmpty);
    });
  });
}
