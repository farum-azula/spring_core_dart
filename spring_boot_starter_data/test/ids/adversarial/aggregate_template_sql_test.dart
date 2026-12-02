// Adversarial tests of JdbcAggregateTemplate on SQL stores, with the
// application of ../../repository/jdbc/app/jdbc_app.dart on SQLite and
// PostgreSQL (SPRING_TEST_POSTGRES_URL or Docker): insert of aggregates
// with children (a list, a map, a set; children with ids of their own),
// insertAll and updateAll that fail half way, a callback that fails after
// an insert with children, an immutable aggregate with a version, a time
// stamp version.
@Tags(['postgres'])
library;

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../../postgres/support.dart';
import '../../repository/jdbc/support.dart';

/// A template on the SQL store of [jdbc], with [callbacks].
JdbcAggregateTemplate _template(
  Jdbc jdbc, [
  List<EntityCallback<Object>> callbacks = const [],
]) => JdbcAggregateTemplate(
  RepositoryFactory(
    mappingContext: jdbc.mapping,
    converter: jdbc.context.getBean<EntityConverter>(),
    jdbcDataSources: {RepositoryFactory.primaryDataSource: jdbc.dataSource},
    callbacks: EntityCallbacks.from(callbacks),
  ),
  store: 'jdbc',
);

PurchaseOrder _order(int? id, String customer) => PurchaseOrder(
  id: id,
  customer: customer,
  lines: [
    OrderLine(sku: 'a', quantity: 1),
    OrderLine(sku: 'b', quantity: 2),
  ],
  notes: {'gift': OrderNote(text: 'wrap it')},
  tags: {OrderTag(label: 'rush')},
);

final class _Boom implements Exception {}

void main() {
  setUpAll(() => SpringLog.handler = (_) {});

  for (final postgres in [false, true]) {
    group(postgres ? 'PostgreSQL' : 'SQLite', () {
      if (postgres && postgresServerSkip == null) {
        usePostgresServer();
      }
      final skip = postgres ? postgresServerSkip : null;

      Future<void> run(Future<void> Function(Jdbc jdbc) body) =>
          withJdbc(body, postgres: postgres);

      Future<int> rows(Jdbc jdbc, String table) =>
          jdbc.jdbc.queryForObject<int>('select count(*) from $table');

      test('insert of an order with its id and children: all read back; an '
          'insertAll with a duplicate keeps no row of the batch', () async {
        await run((jdbc) async {
          final template = _template(jdbc);
          final inserted = await template.insert(_order(50, 'ada'));
          expect(inserted.id, 50);
          final found = (await jdbc.sqlOrders.findById(50))!;
          expect(found.lines.map((l) => l.sku), ['a', 'b']);
          expect(found.notes['gift']!.text, 'wrap it');
          expect(found.tags.single.label, 'rush');
          await expectLater(
            template.insertAll([_order(51, 'bob'), _order(50, 'dup')]),
            throwsA(isA<DuplicateKeyException>()),
          );
          expect(await rows(jdbc, 'orders'), 1);
          expect(await rows(jdbc, 'order_lines'), 2);
          expect(await rows(jdbc, 'order_notes'), 1);
          expect(await rows(jdbc, 'order_tags'), 1);
        });
      }, skip: skip);

      test('an AfterSaveCallback that fails after an insert with children '
          'leaves no row of the aggregate', () async {
        await run((jdbc) async {
          final template = _template(jdbc, [
            AfterSaveCallback<PurchaseOrder>((_) => throw _Boom()),
          ]);
          await expectLater(
            template.insert(_order(60, 'ada')),
            throwsA(isA<_Boom>()),
          );
          expect(await rows(jdbc, 'orders'), 0);
          expect(await rows(jdbc, 'order_lines'), 0);
          expect(await rows(jdbc, 'order_tags'), 0);
        });
      }, skip: skip);

      test('insert of a shelf whose slots have no ids: the database gives '
          'them; update of it replaces the slots', () async {
        await run((jdbc) async {
          final template = _template(jdbc);
          final shelf = await template.insert(
            Shelf(
              id: 7,
              name: 'top',
              slots: [
                Slot(label: 'x'),
                Slot(label: 'y'),
              ],
            ),
          );
          final found = (await jdbc.sqlShelves.findById(shelf.id!))!;
          expect(found.slots.map((s) => s.label), ['x', 'y']);
          expect(found.slots.every((s) => s.id != null), isTrue);
          await template.update(found..slots = [Slot(label: 'z')]);
          expect(
            (await jdbc.sqlShelves.findById(7))!.slots.map((s) => s.label),
            ['z'],
          );
          expect(await rows(jdbc, 'slots'), 1);
        });
      }, skip: skip);

      test('immutable accounts: insert sets version 1 whatever it was; '
          'updateAll with a stale second version changes none', () async {
        await run((jdbc) async {
          final template = _template(jdbc);
          final a = await template.insert(
            const Account(iban: 'A', owner: 'ada', version: 4),
          );
          final b = await template.insert(
            const Account(iban: 'B', owner: 'bob'),
          );
          expect([a.version, b.version], [1, 1]);
          await expectLater(
            template.updateAll([
              Account(iban: 'A', owner: 'ada2', version: a.version),
              const Account(iban: 'B', owner: 'bob2', version: 9),
            ]),
            throwsA(isA<OptimisticLockingFailureException>()),
          );
          final stored = (await jdbc.sqlAccounts.findById('A'))!;
          expect(stored.owner, 'ada');
          expect(stored.version, 1);
          await expectLater(
            template.update(const Account(iban: 'Z', owner: 'z', version: 1)),
            throwsA(isA<OptimisticLockingFailureException>()),
          );
        });
      }, skip: skip);

      test('a time stamp version: insert replaces a given stamp with the '
          'time of the write; update checks it', () async {
        await run((jdbc) async {
          final template = _template(jdbc);
          final old = DateTime.utc(2000);
          final inserted = await template.insert(
            Ticket(id: 3, subject: 's', stamp: old),
          );
          expect(inserted.stamp!.isAfter(old), isTrue);
          final updated = await template.update(inserted..subject = 't');
          expect(
            updated.stamp!.isAfter(inserted.stamp!) ||
                updated.stamp == inserted.stamp,
            isTrue,
          );
          await expectLater(
            template.update(Ticket(id: 3, subject: 'stale', stamp: old)),
            throwsA(isA<OptimisticLockingFailureException>()),
          );
        });
      }, skip: skip);
    });
  }
}
