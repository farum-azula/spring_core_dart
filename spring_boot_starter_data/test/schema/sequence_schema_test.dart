// The sequences of @Sequence ids in the schema: SQLite has none, so such an
// entity fails the validation and the creation; the statements a PostgreSQL
// schema gets (the server itself: ../postgres/postgres_ids_test.dart).
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../postgres/fake_postgres.dart';
import '../store/ids/support.dart';
import 'support.dart';

const _noSequences =
    "Invoice.id, Receipt.id: @Sequence('invoice_seq') takes the id from a "
    'database sequence, and sqlite has no sequences: use a database that '
    'has them (PostgreSQL), or let the database give the id (an identity '
    'column: remove @Sequence) or the application (a BeforeConvertCallback)';

void main() {
  late RelationalMappingContext mapping;
  late PersistentEntity<Invoice> invoice;
  late PersistentEntity<Receipt> receipt;
  late PersistentEntity<Voucher> voucher;
  late PersistentEntity<Document> document;

  setUpAll(() => SpringLog.handler = (_) {});

  setUp(() {
    mapping = idsContext();
    invoice = mapping.getRequiredPersistentEntity<Invoice>();
    receipt = mapping.getRequiredPersistentEntity<Receipt>();
    voucher = mapping.getRequiredPersistentEntity<Voucher>();
    document = mapping.getRequiredPersistentEntity<Document>();
  });

  test('the model lists each sequence once, with the ids that use it', () {
    final model = SchemaModel.of([invoice, receipt, invoice, document]);
    expect(model.sequences, hasLength(1));
    expect(model.sequences.single.name, invoiceSequence);
    expect(model.sequences.single.users, ['Invoice.id', 'Receipt.id']);
    final id = model.tables
        .firstWhere((t) => t.name == 'invoices')
        .columns
        .firstWhere((c) => c.name == 'id');
    // The sequence gives the id: the column is no identity.
    expect(id.identity, isFalse);
    expect(id.primaryKey, isTrue);
  });

  group('SQLite', () {
    test('validate refuses a @Sequence id, once for a shared sequence, '
        'even when the tables fit', () async {
      final db = await memorySource();
      await run(
        db,
        'CREATE TABLE invoices (id INTEGER PRIMARY KEY, number '
        'TEXT NOT NULL)',
      );
      await run(
        db,
        'CREATE TABLE receipts (id INTEGER PRIMARY KEY, number '
        'TEXT NOT NULL)',
      );
      final report = await SchemaValidator(db).validate([invoice, receipt]);
      expect(report.problems, [_noSequences]);
    });

    test('the start fails with the validation error', () async {
      final db = await memorySource();
      await run(
        db,
        'CREATE TABLE invoices (id INTEGER PRIMARY KEY, number '
        'TEXT NOT NULL)',
      );
      final error = await failure<SchemaValidationException>(
        () => DatabaseInitializer(db, entities: [invoice]).initialize(),
      );
      expect(
        error.problems.single,
        allOf(
          startsWith("Invoice.id: @Sequence('invoice_seq')"),
          contains('sqlite has no sequences'),
        ),
      );
    });

    test('create refuses a @Sequence id and creates nothing', () async {
      final db = await memorySource();
      final error = await failure<SchemaException>(
        () => SchemaCreator(db).create([invoice, receipt, document]),
      );
      expect(error.message, contains(_noSequences));
      expect(await tablesOf(db), isEmpty);
      expect(
        await failure<SchemaException>(
          () => DatabaseInitializer(
            db,
            settings: const DatabaseInitSettings(schema: SchemaMode.create),
            entities: [invoice],
          ).initialize(),
        ),
        isA<SchemaException>(),
      );
    });

    test('drop has no sequence to drop', () async {
      final db = await memorySource();
      final statements = SchemaCreator(db).dropStatements([invoice]);
      expect(statements, ['DROP TABLE IF EXISTS "invoices"']);
    });
  });

  group('PostgreSQL statements', () {
    late SchemaCreator creator;

    setUp(() {
      final source = PooledDataSource(
        name: 'pg',
        driver: PostgresJdbcDriver(FakeBinding()),
        settings: ConnectionSettings(
          url: Uri.parse('postgresql://u:p@localhost/db?sslmode=disable'),
        ),
        pool: const PoolSettings(maxSize: 1),
      );
      addTearDown(source.close);
      creator = SchemaCreator(source);
    });

    test('create makes each sequence once, before the tables', () {
      final statements = creator.createStatements([invoice, receipt]);
      expect(statements.first, 'CREATE SEQUENCE IF NOT EXISTS "invoice_seq"');
      expect(
        statements.where((s) => s.contains('SEQUENCE')),
        hasLength(1),
      );
      final table = statements.firstWhere((s) => s.contains('"invoices"'));
      expect(table, contains('"id" BIGINT NOT NULL PRIMARY KEY'));
      expect(table, isNot(contains('IDENTITY')));
    });

    test('an id without @Sequence stays an identity', () {
      final statements = creator.createStatements([invoice, document]);
      expect(
        statements.where((s) => s.contains('SEQUENCE')),
        ['CREATE SEQUENCE IF NOT EXISTS "invoice_seq"'],
      );
    });

    test('quotes an odd name, with its schema', () {
      final statements = creator.createStatements([voucher]);
      expect(
        statements.first,
        'CREATE SEQUENCE IF NOT EXISTS "voucher ""seq\'s ?"',
      );
      expect(
        const PostgresDialect().createSequenceStatement(
          'a"b',
          schema: 'my schema',
        ),
        'CREATE SEQUENCE IF NOT EXISTS "my schema"."a""b"',
      );
    });

    test('drop removes the sequences after the tables', () {
      expect(creator.dropStatements([invoice, receipt]), [
        'DROP TABLE IF EXISTS "receipts"',
        'DROP TABLE IF EXISTS "invoices"',
        'DROP SEQUENCE IF EXISTS "invoice_seq"',
      ]);
    });
  });
}
