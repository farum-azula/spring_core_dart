// How the stores give ids: the values of a sequence (SequenceDataStore), a
// String id the store generates (memory) or reads back from the column's
// default (SQL), and what they refuse. PostgreSQL itself is in
// ../../postgres/postgres_ids_test.dart.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../../postgres/fake_postgres.dart';
import '../../schema/support.dart' show memorySource;
import 'support.dart';

void main() {
  late RelationalMappingContext mapping;
  late PersistentEntity<Invoice> invoice;
  late PersistentEntity<Receipt> receipt;
  late PersistentEntity<Document> document;
  late PersistentEntity<Stamp> stamp;

  setUpAll(() => SpringLog.handler = (_) {});

  setUp(() {
    mapping = idsContext();
    invoice = mapping.getRequiredPersistentEntity<Invoice>();
    receipt = mapping.getRequiredPersistentEntity<Receipt>();
    document = mapping.getRequiredPersistentEntity<Document>();
    stamp = mapping.getRequiredPersistentEntity<Stamp>();
  });

  test('the @Sequence of an id is on its property', () {
    expect(invoice.idProperty!.hasSequence, isTrue);
    expect(invoice.idProperty!.sequence!.value, invoiceSequence);
    expect(invoice.idProperty!.sequence!.schema, isNull);
    expect(document.idProperty!.hasSequence, isFalse);
    expect(invoice.properties[1].sequence, isNull);
  });

  group('the memory store', () {
    late InMemoryDataStore store;

    setUp(() => store = InMemoryDataStore(converter: EntityConverter()));

    test('has sequences', () {
      expect(store, isA<SequenceDataStore>());
      expect(store.capabilities.sequences, isTrue);
      expect(store.capabilities.supports(DataStoreCapability.sequences), true);
    });

    test('counts each sequence from 1', () async {
      const sequence = Sequence('a_seq');
      expect(await store.nextSequenceValue(sequence), 1);
      expect(await store.nextSequenceValue(sequence), 2);
      expect(await store.nextSequenceValue(sequence), 3);
      expect(await store.nextSequenceValue(const Sequence('b_seq')), 1);
    });

    test('tells sequences apart by schema and by case', () async {
      expect(await store.nextSequenceValue(const Sequence('s')), 1);
      expect(await store.nextSequenceValue(const Sequence('s')), 2);
      expect(
        await store.nextSequenceValue(const Sequence('s', schema: 'other')),
        1,
      );
      expect(await store.nextSequenceValue(const Sequence('S')), 1);
      expect(await store.nextSequenceValue(const Sequence('s')), 3);
    });

    test('shares a sequence between the entities that name it', () async {
      final invoices = invoice.idProperty!.sequence!;
      final receipts = receipt.idProperty!.sequence!;
      expect(await store.nextSequenceValue(invoices), 1);
      expect(await store.nextSequenceValue(receipts), 2);
      expect(await store.nextSequenceValue(invoices), 3);
    });

    test('gives values that a rollback does not take back', () async {
      const sequence = Sequence(invoiceSequence);
      await TransactionTemplate(store.transactionManager).execute((
        status,
      ) async {
        expect(await store.nextSequenceValue(sequence), 1);
        expect(await store.nextSequenceValue(sequence), 2);
        status.setRollbackOnly();
      });
      await expectLater(
        TransactionTemplate(store.transactionManager).execute((_) async {
          expect(await store.nextSequenceValue(sequence), 3);
          throw StateError('rolled back');
        }),
        throwsStateError,
      );
      expect(await store.nextSequenceValue(sequence), 4);
    });

    test('gives values concurrently without repeating one', () async {
      const sequence = Sequence(invoiceSequence);
      final values = await Future.wait([
        for (var i = 0; i < 50; i++) store.nextSequenceValue(sequence),
      ]);
      expect(values.toSet(), hasLength(50));
      expect(values.toSet(), {for (var i = 1; i <= 50; i++) i});
    });

    test('starts the sequences again with clear', () async {
      expect(await store.nextSequenceValue(const Sequence('s')), 1);
      store.clear();
      expect(await store.nextSequenceValue(const Sequence('s')), 1);
    });

    test('inserts an entity whose id the repository took', () async {
      final value = await store.nextSequenceValue(
        invoice.idProperty!.sequence!,
      );
      final saved = await store.insert(
        invoice,
        Invoice(id: value, number: 'A-1'),
      );
      expect(saved.id, 1);
      expect((await store.findById(invoice, 1))!.number, 'A-1');
    });

    test('keeps the id an entity is given', () async {
      final saved = await store.insert(invoice, Invoice(id: 42, number: 'x'));
      expect(saved.id, 42);
      expect((await store.findById(invoice, 42))!.number, 'x');
      // The store took nothing from the sequence.
      expect(await store.nextSequenceValue(invoice.idProperty!.sequence!), 1);
    });

    test('gives a null String id a random version 4 UUID', () async {
      final first = await store.insert(document, Document(title: 'one'));
      final second = await store.insert(document, Document(title: 'two'));
      expect(isUuid4(first.id), isTrue, reason: first.id);
      expect(isUuid4(second.id), isTrue, reason: second.id);
      expect(first.id, isNot(second.id));
      expect((await store.findById(document, first.id!))!.title, 'one');
    });

    test('gives the null String ids of children UUIDs too', () async {
      final saved = await store.insert(
        document,
        Document(
          title: 'd',
          sheets: [
            Sheet('p1'),
            Sheet('p2', id: 'mine'),
          ],
        ),
      );
      final found = (await store.findById(document, saved.id!))!;
      expect(isUuid4(found.sheets[0].id), isTrue, reason: found.sheets[0].id);
      expect(found.sheets[1].id, 'mine');
    });

    test('updates, finds and deletes by a generated String id', () async {
      final saved = await store.insert(document, Document(title: 'old'));
      final updated = await store.update(document, saved..title = 'new');
      expect(updated.version, 2);
      expect((await store.findById(document, saved.id!))!.title, 'new');
      expect(
        await store.find(
          document,
          criteria: Criteria(
            const [
              OrPart([Part('id')]),
            ],
            [saved.id],
          ),
        ),
        hasLength(1),
      );
      expect(await store.deleteById(document, saved.id!), isTrue);
      expect(await store.findById(document, saved.id!), isNull);
    });

    test('keeps a String id it is given, and refuses it twice', () async {
      final saved = await store.insert(document, Document(title: 'a', id: 'k'));
      expect(saved.id, 'k');
      await expectLater(
        store.insert(document, Document(title: 'b', id: 'k')),
        throwsA(isA<DuplicateKeyException>()),
      );
    });

    test('refuses a null id it cannot generate, saying how to give it', () {
      expect(
        store.insert(stamp, Stamp(label: 'x')),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Stamp.id is null'),
              contains('an int (counting) or a String (a random UUID)'),
              contains('not a DateTime'),
              contains('BeforeConvertCallback'),
            ),
          ),
        ),
      );
    });
  });

  group('the JDBC store on SQLite', () {
    late DataSource source;
    late JdbcDataStore store;

    Future<void> execute(String sql) =>
        JdbcTemplate(source).execute(sql).then((_) {});

    setUp(() async {
      source = await memorySource();
      store = JdbcDataStore(dataSource: source, converter: EntityConverter());
    });

    test('has no sequences, and refuses a value naming both', () async {
      expect(store, isA<SequenceDataStore>());
      expect(store.capabilities.sequences, isFalse);
      await expectLater(
        store.nextSequenceValue(const Sequence('invoice_seq', schema: 'b')),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('the sequence b.invoice_seq'),
              contains('sqlite has no sequences'),
              contains('BeforeConvertCallback'),
            ),
          ),
        ),
      );
    });

    test('reads a String id back from the default of its column', () async {
      await execute(
        'CREATE TABLE documents (id TEXT PRIMARY KEY DEFAULT '
        "('doc-' || lower(hex(randomblob(8)))), title TEXT NOT NULL, "
        'version INTEGER NOT NULL)',
      );
      await execute(
        'CREATE TABLE sheets (id TEXT DEFAULT (lower(hex(randomblob(4)))), '
        'documents_id TEXT NOT NULL, documents_key INTEGER NOT NULL, '
        'text TEXT NOT NULL)',
      );
      final saved = await store.insert(
        document,
        Document(
          title: 'one',
          sheets: [
            Sheet('p1'),
            Sheet('p2', id: 'mine'),
          ],
        ),
      );
      expect(saved.id, startsWith('doc-'));
      expect(saved.version, 1);
      final found = (await store.findById(document, saved.id!))!;
      expect(found.title, 'one');
      expect(found.sheets.map((p) => p.text), ['p1', 'p2']);
      // The null id of a child is left out, so the column's default is used.
      expect(found.sheets[0].id, hasLength(8));
      expect(found.sheets[1].id, 'mine');
      await store.update(document, found..title = 'two');
      expect((await store.findById(document, saved.id!))!.title, 'two');
      expect(await store.deleteById(document, saved.id!), isTrue);
      expect(await store.count(document), 0);
    });

    test('refuses a String id whose column has no default, and keeps no '
        'row', () async {
      await execute(
        'CREATE TABLE documents (id TEXT PRIMARY KEY, title TEXT NOT NULL, '
        'version INTEGER NOT NULL)',
      );
      await execute(
        'CREATE TABLE sheets (id TEXT, documents_id TEXT, documents_key '
        'INTEGER, text TEXT)',
      );
      await expectLater(
        store.insert(document, Document(title: 'one')),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Document.id is null'),
              contains('gave the new row of documents none'),
              contains('BeforeConvertCallback with an IdGenerator'),
              contains('DEFAULT gen_random_uuid()'),
            ),
          ),
        ),
      );
      expect(
        await JdbcTemplate(
          source,
        ).queryForObject<int>('SELECT count(*) FROM documents'),
        0,
      );
    });

    test('no longer says a String id cannot be generated', () async {
      await execute(
        "CREATE TABLE documents (id TEXT PRIMARY KEY DEFAULT ('x'), title "
        'TEXT NOT NULL, version INTEGER NOT NULL)',
      );
      await execute(
        'CREATE TABLE sheets (id TEXT, documents_id TEXT, documents_key '
        'INTEGER, text TEXT)',
      );
      final saved = await store.insert(document, Document(title: 'one'));
      expect(saved.id, 'x');
    });

    test('keeps an id it is given', () async {
      await execute(
        'CREATE TABLE invoices (id INTEGER PRIMARY KEY, number TEXT NOT NULL)',
      );
      final saved = await store.insert(invoice, Invoice(id: 7, number: 'n'));
      expect(saved.id, 7);
      expect((await store.findById(invoice, 7))!.number, 'n');
    });

    test('still reads an int id back from the identity column', () async {
      await execute(
        'CREATE TABLE receipts (id INTEGER PRIMARY KEY, number TEXT NOT NULL)',
      );
      final first = await store.insert(receipt, Receipt(number: 'a'));
      final second = await store.insert(receipt, Receipt(number: 'b'));
      expect([first.id, second.id], [1, 2]);
    });
  });

  group('the SQLite driver', () {
    test('returns the value of the key column, else the rowid', () async {
      final source = await memorySource();
      final jdbc = JdbcTemplate(source);
      await jdbc.execute(
        "CREATE TABLE t (code TEXT PRIMARY KEY DEFAULT ('c-1'), n INTEGER)",
      );
      final byColumn = KeyHolder();
      final changed = await jdbc.updateWithKeyHolder(
        'INSERT INTO t (n) VALUES (?)',
        [1],
        byColumn,
        keyColumn: 'code',
      );
      expect(changed, 1);
      expect(byColumn.key, 'c-1');
      final byRowid = KeyHolder();
      await jdbc.updateWithKeyHolder(
        "INSERT INTO t (code, n) VALUES ('c-2', ?)",
        [2],
        byRowid,
      );
      expect(byRowid.key, 2);
    });

    test('quotes the key column', () async {
      final source = await memorySource();
      final jdbc = JdbcTemplate(source);
      await jdbc.execute(
        'CREATE TABLE t ("odd ""key" TEXT DEFAULT (\'k\'), n INTEGER)',
      );
      final holder = KeyHolder();
      await jdbc.updateWithKeyHolder(
        'INSERT INTO t (n) VALUES (?)',
        [1],
        holder,
        keyColumn: 'odd "key',
      );
      expect(holder.key, 'k');
    });
  });

  group('the JDBC store on PostgreSQL, without a server', () {
    late FakeBinding binding;
    late JdbcDataStore store;

    setUp(() {
      binding = FakeBinding()
        ..answer = (ran) => ran.sql.startsWith('SELECT nextval')
            ? const PostgresResult(
                ['nextval'],
                [
                  [41],
                ],
                0,
              )
            : noRows();
      final source = PooledDataSource(
        name: 'pg',
        driver: PostgresJdbcDriver(binding),
        settings: ConnectionSettings(
          url: Uri.parse('postgresql://u:p@localhost/db?sslmode=disable'),
        ),
        pool: const PoolSettings(maxSize: 1),
      );
      addTearDown(source.close);
      store = JdbcDataStore(dataSource: source, converter: EntityConverter());
    });

    test('has sequences', () {
      expect(store.capabilities.sequences, isTrue);
    });

    test('reads nextval of the quoted name', () async {
      expect(
        await store.nextSequenceValue(const Sequence(invoiceSequence)),
        41,
      );
      expect(
        binding.sessions.single.statements.last,
        'SELECT nextval(\'"invoice_seq"\')',
      );
    });

    test('escapes an odd name and schema', () async {
      await store.nextSequenceValue(
        const Sequence(oddSequence, schema: "o'dd \"schema"),
      );
      expect(
        binding.sessions.single.statements.last,
        'SELECT nextval(\'"o\'\'dd ""schema"."voucher ""seq\'\'s ?"\')',
      );
    });

    test('reads it in the running transaction', () async {
      await TransactionTemplate(store.transactionManager).execute((_) async {
        await store.nextSequenceValue(const Sequence(invoiceSequence));
      });
      final statements = binding.sessions.single.statements;
      final at = statements.indexWhere((s) => s.startsWith('SELECT nextval'));
      expect(statements[at - 1], startsWith('BEGIN'));
      expect(statements[at + 1], 'COMMIT');
    });
  });
}
