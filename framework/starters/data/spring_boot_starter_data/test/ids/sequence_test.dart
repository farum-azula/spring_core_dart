// Ids from a database sequence, end to end through the generated
// application of sequence_app/sequence_app.dart: on the memory store and
// PostgreSQL (SPRING_TEST_POSTGRES_URL or Docker) the values of the
// sequence, shared by two entities, a given id kept, 0 as no id yet for a
// non-nullable int, values not given back by a rollback,
// JdbcAggregateTemplate.insert; on SQLite the start refused, naming the
// entities.
@Tags(['postgres'])
library;

import 'dart:io';

import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../postgres/support.dart';
import '../spring_gen/ids/sequence_app/sequence_app.spring.dart';
import 'sequence_app/sequence_app.dart';

ApplicationContextRunner _runner(List<String> properties) =>
    const ApplicationContextRunner()
        .withUserConfiguration($application)
        .withAutoConfiguration(springBootStarterDataAutoConfiguration)
        .withPropertyValues(['logging.level.root=warn', ...properties]);

Future<void> _withApp(
  List<String> properties,
  Future<void> Function(AssertableApplicationContext context) body,
) => _runner(properties).runAsync((context) async {
  if (context.startupFailure case final failure?) {
    fail('The application did not start: $failure');
  }
  await body(context);
});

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

      test('the ids come from the sequence, shared by tickets and tasks; a '
          'given id is kept and takes no value', () async {
        await _withApp(await store(), (context) async {
          final tickets = context.getBean<TicketRepository>();
          final tasks = context.getBean<TaskRepository>();
          expect((await tickets.save(Ticket(subject: 'a'))).id, 1);
          expect((await tasks.save(Task(title: 'b'))).id, 2);
          expect((await tickets.save(Ticket(subject: 'c'))).id, 3);
          // An id given by the application: inserted by the template (save
          // would update it), and it takes no value of the sequence.
          final given = await context.getBean<JdbcAggregateTemplate>().insert(
            Ticket(subject: 'd', id: 100),
          );
          expect(given.id, 100);
          expect((await tickets.save(Ticket(subject: 'e'))).id, 4);
          expect(
            (await tickets.findAll()).map((t) => t.id),
            unorderedEquals([1, 3, 100, 4]),
          );
        });
      }, skip: skip);

      test('a non-nullable int id: 0 is no id yet (new, from the sequence); '
          'another value is an existing task', () async {
        await _withApp(await store(), (context) async {
          final tasks = context.getBean<TaskRepository>();
          final saved = await tasks.save(Task(title: 'first'));
          expect(saved.id, 1);
          saved.title = 'renamed';
          final updated = await tasks.save(saved);
          expect(updated.id, 1);
          expect(await tasks.count(), 1);
          await expectLater(
            tasks.save(Task(title: 'missing', id: 50)),
            throwsA(isA<IncorrectUpdateSemanticsDataAccessException>()),
          );
        });
      }, skip: skip);

      test(
        'a value is not given back when the transaction rolls back',
        () async {
          await _withApp(await store(), (context) async {
            final tickets = context.getBean<TicketRepository>();
            final template = context.getBean<TransactionTemplate>();
            await expectLater(
              template.execute((_) async {
                await tickets.save(Ticket(subject: 'undone'));
                throw StateError('roll back');
              }),
              throwsA(isA<StateError>()),
            );
            expect(await tickets.count(), 0);
            expect((await tickets.save(Ticket(subject: 'kept'))).id, 2);
          });
        },
        skip: skip,
      );

      test(
        'JdbcAggregateTemplate.insert takes the id from the sequence too',
        () async {
          await _withApp(await store(), (context) async {
            final template = context.getBean<JdbcAggregateTemplate>();
            final inserted = await template.insert(Ticket(subject: 'x'));
            expect(inserted.id, 1);
            final insertedTask = await template.insert(Task(title: 'y'));
            expect(insertedTask.id, 2);
          });
        },
        skip: skip,
      );
    });
  }

  group('SQLite, which has no sequences', () {
    late Directory directory;
    setUp(() => directory = Directory.systemTemp.createTempSync('sequences'));
    tearDown(() => directory.deleteSync(recursive: true));

    test('schema=create refuses to start, naming the entity', () async {
      await _runner([
        'spring.datasource.url=sqlite:file:${directory.path}/s.db',
        'spring.data.store=jdbc',
        'spring.data.jdbc.schema=create',
      ]).runAsync((context) async {
        // The repository, made first, refuses; the schema's own refusal is
        // in sequence_schema_test.dart.
        final failure = '${context.startupFailure}';
        expect(failure, contains('Ticket.id'));
        expect(failure, contains('sequences'));
      });
    });

    test('without a schema step the repositories refuse, at their '
        'creation', () async {
      await _runner([
        'spring.datasource.url=sqlite:file:${directory.path}/s.db',
        'spring.data.store=jdbc',
        'spring.data.jdbc.schema=none',
      ]).runAsync((context) async {
        final failure = '${context.startupFailure}';
        expect(failure, contains('@Sequence on Ticket.id'));
        expect(failure, contains('a store with database sequences'));
      });
    });
  });
}
