// Adversarial tests of @Sequence ids through the generated application of
// ../sequence_app/sequence_app.dart, on the memory store and PostgreSQL
// (SPRING_TEST_POSTGRES_URL or Docker): where the sequence's value comes
// among the events and callbacks, a callback that gives the id itself,
// concurrent saves, sequences in nested and rolled back transactions, and
// insertAll/updateAll that fail half way.
@Tags(['postgres'])
library;

import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../postgres/support.dart';
import '../../spring_gen/ids/sequence_app/sequence_app.spring.dart';
import '../sequence_app/sequence_app.dart';

ApplicationContextRunner _runner(
  List<String> properties, [
  List<EntityCallback<Object>> callbacks = const [],
]) {
  var runner = const ApplicationContextRunner()
      .withUserConfiguration($application)
      .withAutoConfiguration(springBootStarterDataAutoConfiguration)
      .withPropertyValues(['logging.level.root=warn', ...properties]);
  for (final (index, callback) in callbacks.indexed) {
    runner = runner.withBean<EntityCallback<Object>>(
      () => callback,
      name: 'sequenceCallback$index',
    );
  }
  return runner;
}

Future<void> _withApp(
  List<String> properties,
  Future<void> Function(AssertableApplicationContext context) body, {
  List<EntityCallback<Object>> callbacks = const [],
}) => _runner(properties, callbacks).runAsync((context) async {
  if (context.startupFailure case final failure?) {
    fail('The application did not start: $failure');
  }
  await body(context);
});

final class _Boom implements Exception {}

void main() {
  final stores = <String, (Future<List<String>> Function(), String?)>{
    'memory': (() async => const <String>[], null),
    'PostgreSQL': (
      () async {
        final schema = await newSchema();
        return [
          'spring.datasource.url=$postgresUrl',
          'spring.datasource.postgresql.search-path=$schema',
          'spring.data.store=jdbc',
          'spring.data.jdbc.schema=create',
        ];
      },
      postgresServerSkip,
    ),
  };

  for (final MapEntry(key: name, value: (store, skip)) in stores.entries) {
    group(name, () {
      if (name == 'PostgreSQL' && skip == null) {
        usePostgresServer();
      }

      test('the value comes after the BeforeSaveEvent and before the '
          'BeforeSaveCallbacks, even one of the lowest order', () async {
        final seen = <String>[];
        await _withApp(
          await store(),
          (context) async {
            context.context.addApplicationListener(
              ApplicationListenerAdapter.of<RelationalEvent<Ticket>>(
                (event) => seen.add(
                  '${'${event.runtimeType}'.split('<').first} '
                  '${event.entity?.id}',
                ),
              ),
            );
            final saved = await context.getBean<TicketRepository>().save(
              Ticket(subject: 'a'),
            );
            expect(saved.id, 1);
            expect(seen, [
              'BeforeConvertEvent null',
              'BeforeConvertCallback null',
              'BeforeSaveEvent null',
              'BeforeSaveCallback 1',
              'AfterSaveEvent 1',
            ]);
          },
          callbacks: [
            BeforeConvertCallback<Ticket>((ticket) {
              seen.add('BeforeConvertCallback ${ticket.id}');
              return ticket;
            }),
            BeforeSaveCallback<Ticket>((ticket) {
              seen.add('BeforeSaveCallback ${ticket.id}');
              return ticket;
            }, order: -1000000),
          ],
        );
      }, skip: skip);

      test('an id a BeforeConvertCallback gives is kept and takes no value '
          'of the sequence', () async {
        await _withApp(
          await store(),
          (context) async {
            final tickets = context.getBean<TicketRepository>();
            expect((await tickets.save(Ticket(subject: 'given'))).id, 500);
            expect((await tickets.save(Ticket(subject: 'plain'))).id, 1);
          },
          callbacks: [
            BeforeConvertCallback<Ticket>(
              (t) => t.subject == 'given' ? (t..id = 500) : t,
            ),
          ],
        );
      }, skip: skip);

      test('a BeforeSaveCallback that fails after the value was taken: '
          'nothing is saved, the value is not given back', () async {
        await _withApp(
          await store(),
          (context) async {
            final tickets = context.getBean<TicketRepository>();
            await expectLater(
              tickets.save(Ticket(subject: 'fail')),
              throwsA(isA<_Boom>()),
            );
            expect(await tickets.count(), 0);
            expect((await tickets.save(Ticket(subject: 'ok'))).id, 2);
          },
          callbacks: [
            BeforeSaveCallback<Ticket>(
              (t) => t.subject == 'fail' ? throw _Boom() : t,
            ),
          ],
        );
      }, skip: skip);

      test("concurrent saves get distinct values, all of the sequence's "
          'first ones', () async {
        await _withApp(await store(), (context) async {
          final tickets = context.getBean<TicketRepository>();
          final tasks = context.getBean<TaskRepository>();
          final saved = await Future.wait([
            for (var i = 0; i < 20; i++) ...[
              tickets.save(Ticket(subject: 't$i')).then((t) => t.id!),
              tasks.save(Task(title: 'k$i')).then((t) => t.id),
            ],
          ]);
          expect(saved.toSet(), {for (var i = 1; i <= 40; i++) i});
          expect(await tickets.count(), 20);
          expect(await tasks.count(), 20);
        });
      }, skip: skip);

      test('concurrent saves inside one transaction share its connection: '
          'distinct values, all kept at the commit', () async {
        await _withApp(await store(), (context) async {
          final tickets = context.getBean<TicketRepository>();
          final manager = context.getBean<PlatformTransactionManager>();
          final ids = await TransactionTemplate(manager).execute(
            (_) => Future.wait([
              for (var i = 0; i < 15; i++)
                tickets.save(Ticket(subject: 't$i')).then((t) => t.id!),
            ]),
          );
          expect(ids.toSet(), {for (var i = 1; i <= 15; i++) i});
          expect(await tickets.count(), 15);
        });
      }, skip: skip);

      test('saveAll in a transaction that rolls back: none kept, the values '
          'gone; a requiresNew inside keeps its own', () async {
        await _withApp(await store(), (context) async {
          final tickets = context.getBean<TicketRepository>();
          final manager = context.getBean<PlatformTransactionManager>();
          await expectLater(
            TransactionTemplate(manager).execute((_) async {
              await tickets.saveAll([
                for (var i = 0; i < 3; i++) Ticket(subject: 'undone $i'),
              ]);
              await TransactionTemplate(
                manager,
                const TransactionDefinition(
                  propagation: Propagation.requiresNew,
                ),
              ).execute((_) => tickets.save(Ticket(subject: 'kept')));
              throw _Boom();
            }),
            throwsA(isA<_Boom>()),
          );
          final left = await tickets.findAll();
          expect(left.single.subject, 'kept');
          expect(left.single.id, 4);
          expect((await tickets.save(Ticket(subject: 'next'))).id, 5);
        });
      }, skip: skip);

      test('insertAll that fails on a duplicate keeps none of the batch; '
          'updateAll that fails on a missing row changes none', () async {
        await _withApp(await store(), (context) async {
          final tickets = context.getBean<TicketRepository>();
          final template = context.getBean<JdbcAggregateTemplate>();
          final first = await tickets.save(Ticket(subject: 'first'));
          await expectLater(
            template.insertAll([
              Ticket(subject: 'new'),
              Ticket(subject: 'dup', id: first.id),
            ]),
            throwsA(isA<DuplicateKeyException>()),
          );
          expect(await tickets.count(), 1);
          await expectLater(
            template.updateAll([
              first..subject = 'changed',
              Ticket(subject: 'ghost', id: 999),
            ]),
            throwsA(isA<IncorrectUpdateSemanticsDataAccessException>()),
          );
          expect((await tickets.findById(first.id!))!.subject, 'first');
          // The value insertAll took for "new" is gone.
          expect((await tickets.save(Ticket(subject: 'x'))).id, 3);
        });
      }, skip: skip);

      test('update of an entity whose id is null is refused and takes no '
          'value', () async {
        await _withApp(await store(), (context) async {
          final template = context.getBean<JdbcAggregateTemplate>();
          await expectLater(
            template.update(Ticket(subject: 'no id')),
            throwsA(isA<DataAccessException>()),
          );
          expect(
            (await context.getBean<TicketRepository>().save(
              Ticket(subject: 'first'),
            )).id,
            1,
          );
        });
      }, skip: skip);
    });
  }
}
