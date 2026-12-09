// Derived finds that return a class of the application (a DTO projection),
// on the in-memory store, on SQLite and, when a PostgreSQL is there, on
// PostgreSQL: the stores read the aggregates and make each into the class,
// the children it takes projected the same way or whole.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../../postgres/support.dart' show postgresServerSkip, usePostgresServer;
import 'support.dart';

void main() {
  for (final store in const ['memory', 'sqlite', 'postgres']) {
    group(
      store,
      () {
        if (store == 'postgres') {
          usePostgresServer();
        }
        _suite(store);
      },
      skip: store == 'postgres' ? postgresServerSkip : null,
      tags: store == 'postgres' ? 'postgres' : null,
    );
  }
}

void _suite(String store) {
  Future<void> run(Future<void> Function(OrderQueries orders) body) =>
      withJdbc(postgres: store == 'postgres', (jdbc) async {
        final orders = store == 'memory' ? jdbc.memoryOrders : jdbc.sqlOrders;
        await orders.saveAll([
          PurchaseOrder(
            customer: 'ada',
            lines: [
              OrderLine(sku: 'pen', quantity: 2),
              OrderLine(sku: 'ink', quantity: 1),
            ],
            notes: {
              'gift': OrderNote(text: 'wrap it'),
              'door': OrderNote(text: 'ring twice'),
            },
            tags: {OrderTag(label: 'rush')},
          ),
          PurchaseOrder(
            customer: 'alan',
            lines: [OrderLine(sku: 'tape', quantity: 3)],
          ),
          PurchaseOrder(customer: 'grace'),
        ]);
        await body(orders);
      });

  test(
    'a list: the properties it takes, its children projected or whole',
    () => run((orders) async {
      final summaries = await orders.readByCustomerStartingWithOrderById('a');
      expect([for (final s in summaries) s.customer], ['ada', 'alan']);
      final ada = summaries.first;
      expect([for (final line in ada.lines) line.sku], ['pen', 'ink']);
      expect(
        {
          for (final note in ada.notes.entries) note.key: note.value.text,
        },
        {'gift': 'wrap it', 'door': 'ring twice'},
      );
      expect([for (final tag in ada.tags) tag.label], ['rush']);
      final alan = summaries.last;
      expect([for (final line in alan.lines) line.sku], ['tape']);
      expect(alan.notes, isEmpty);
      expect(alan.tags, isEmpty);
    }),
  );

  test(
    'the first in the order asked, and the only one',
    () => run((orders) async {
      final again = await orders.save(PurchaseOrder(customer: 'ada'));
      final first = await orders.getFirstByCustomerOrderByIdDesc('ada');
      expect(first?.id, again.id);
      expect(first?.customer, 'ada');
      expect(await orders.getFirstByCustomerOrderByIdDesc('nobody'), isNull);

      expect((await orders.queryByCustomer('grace')).customer, 'grace');
      await expectLater(
        orders.queryByCustomer('nobody'),
        throwsA(isA<EmptyResultDataAccessException>()),
      );
      await expectLater(
        orders.queryByCustomer('ada'),
        throwsA(isA<IncorrectResultSizeDataAccessException>()),
      );
    }),
  );

  test(
    'a page, with the count of every match',
    () => run((orders) async {
      final page = await orders.searchByCustomerStartingWith(
        'a',
        PageRequest.of(1, 1, Sort.by(['customer'])),
      );
      expect([for (final o in page.content) o.customer], ['alan']);
      expect(page.totalElements, 2);
    }),
  );

  test(
    'a stream',
    () => run((orders) async {
      final streamed = await orders.streamByCustomer('ada').toList();
      expect(
        [for (final line in streamed.single.lines) line.sku],
        [
          'pen',
          'ink',
        ],
      );
      expect(streamed.single.notes.keys, unorderedEquals(['gift', 'door']));
    }),
  );
}
