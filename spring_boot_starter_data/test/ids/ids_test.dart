// Ids as an application gets them, end to end through the generated
// application of app/ids_app.dart, on the memory store, SQLite and
// PostgreSQL (the last with SPRING_TEST_POSTGRES_URL or Docker): a UUID a
// callback class makes, a UUID the database makes, a Persistable with a
// natural key, JdbcAggregateTemplate.insert of an id that arrives set, the
// ordered callbacks and the @EventListener methods of the entity events.
@Tags(['postgres'])
library;

import 'dart:io';

import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../postgres/support.dart';
import '../spring_gen/ids/app/ids_app.spring.dart';
import 'app/ids_app.dart';

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

/// A store to run the tests on: its properties, made per test.
typedef _Store = Future<List<String>> Function();

ApplicationContextRunner _runner(List<String> properties) =>
    const ApplicationContextRunner()
        .withUserConfiguration($application)
        .withAutoConfiguration(springBootStarterDataAutoConfiguration)
        .withPropertyValues(['logging.level.root=warn', ...properties]);

Future<void> _withApp(
  _Store store,
  Future<void> Function(AssertableApplicationContext context) body,
) async {
  final properties = await store();
  await _runner(properties).runAsync((context) async {
    if (context.startupFailure case final failure?) {
      fail('The application did not start: $failure');
    }
    await body(context);
  });
}

void main() {
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('ids_test'));
  tearDown(() => directory.deleteSync(recursive: true));

  final stores = <String, (_Store, String?)>{
    'memory': (() async => const <String>[], null),
    'SQLite': (
      () async => [
        'spring.datasource.url=sqlite:file:${directory.path}/ids.db',
        'spring.data.store=jdbc',
        'spring.data.jdbc.schema=create',
      ],
      null,
    ),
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

      test('a new note gets a UUID from the callback class; the ordered '
          '@Bean callback runs before the unordered one; the events are '
          'heard', () async {
        await _withApp(store, (context) async {
          final notes = context.getBean<NoteRepository>();
          final events = context.getBean<NoteEvents>();
          final saved = await notes.save(Note(text: '  hello  '));
          expect(saved.id, matches(_uuid));
          expect(saved.text, 'hello');
          // The trim (@Order(1)) ran before NoteChecks saw the text.
          expect(context.getBean<NoteChecks>().seen, ['hello']);
          expect(events.events, ['saved hello']);
          final found = (await notes.findById(saved.id!))!;
          expect(found.text, 'hello');
          expect((await notes.findByText('hello')).single.id, saved.id);
          expect(events.events, ['saved hello', 'read hello', 'read hello']);
          // A save of a note with its id updates it.
          found.text = 'changed';
          final updated = await notes.save(found);
          expect(updated.id, saved.id);
          expect(await notes.count(), 1);
          await notes.delete(updated);
          expect(events.events.last, 'deleted true');
          expect(await notes.count(), 0);
        });
      }, skip: skip);

      test('ids differ for every note; saveAll gives each its own', () async {
        await _withApp(store, (context) async {
          final notes = context.getBean<NoteRepository>();
          final saved = await notes.saveAll([
            for (var i = 0; i < 20; i++) Note(text: 'n$i'),
          ]);
          expect(saved.map((n) => n.id).toSet(), hasLength(20));
          expect(await notes.count(), 20);
        });
      }, skip: skip);

      test('a note that arrives with its id: JdbcAggregateTemplate.insert '
          'inserts it, save would update a row that is not there', () async {
        await _withApp(store, (context) async {
          final template = context.getBean<JdbcAggregateTemplate>();
          final notes = context.getBean<NoteRepository>();
          const id = '0f8fad5b-d9cb-469f-a165-70867728950e';
          await expectLater(
            notes.save(Note(id: id, text: 'from a device')),
            throwsA(isA<IncorrectUpdateSemanticsDataAccessException>()),
          );
          final inserted = await template.insert(
            Note(id: id, text: 'from a device'),
          );
          expect(inserted.id, id);
          expect((await notes.findById(id))!.text, 'from a device');
          await expectLater(
            template.insert(Note(id: id, text: 'twice')),
            throwsA(isA<DuplicateKeyException>()),
          );
        });
      }, skip: skip);

      test('Persistable: new when it says so, whatever its id; the flag is '
          'not stored', () async {
        await _withApp(store, (context) async {
          final currencies = context.getBean<CurrencyRepository>();
          await currencies.save(Currency('EUR', 'Euro')..isNew = true);
          await currencies.save(Currency('EUR', 'Euro (EUR)'));
          final loaded = (await currencies.findById('EUR'))!;
          expect(loaded.name, 'Euro (EUR)');
          expect(loaded.isNew, isFalse);
          expect(await currencies.count(), 1);
          await expectLater(
            currencies.save(Currency('EUR', 'again')..isNew = true),
            throwsA(isA<DuplicateKeyException>()),
          );
          if (name != 'memory') {
            final columns = await _columns(context, 'currencies');
            expect(columns, unorderedEquals(['id', 'name']));
          }
        });
      }, skip: skip);
    });
  }

  group('a UUID the database gives', () {
    test('memory: the store gives a random UUID', () async {
      await _withApp(stores['memory']!.$1, (context) async {
        final members = context.getBean<MemberRepository>();
        final saved = await members.save(Member(name: 'ada'));
        expect(saved.id, matches(_uuid));
        expect((await members.findById(saved.id!))!.name, 'ada');
      });
    });

    group('PostgreSQL', () {
      if (postgresServerSkip == null) {
        usePostgresServer();
      }

      test('a uuid column with DEFAULT gen_random_uuid(): left out of the '
          'insert, read back; found, updated and deleted by it', () async {
        final schema = await newSchema();
        final source = await postgresSource(schema);
        await JdbcTemplate(source).execute(
          'CREATE TABLE members (id uuid PRIMARY KEY DEFAULT '
          'gen_random_uuid(), name text NOT NULL)',
        );
        await _withApp(
          () async => [
            'spring.datasource.url=$postgresUrl',
            'spring.datasource.postgresql.search-path=$schema',
            'spring.data.store=jdbc',
            'spring.data.jdbc.schema=none',
          ],
          (context) async {
            final members = context.getBean<MemberRepository>();
            final saved = await members.save(Member(name: 'ada'));
            expect(saved.id, matches(_uuid));
            final found = (await members.findById(saved.id!))!;
            expect(found.name, 'ada');
            found.name = 'grace';
            await members.save(found);
            expect((await members.findById(saved.id!))!.name, 'grace');
            await members.deleteById(saved.id!);
            expect(await members.count(), 0);
          },
        );
      }, skip: postgresServerSkip);
    });
  });
}

// The columns of [table] in the database of [context].
Future<List<String>> _columns(
  AssertableApplicationContext context,
  String table,
) async {
  final jdbc = JdbcTemplate(context.getBean<DataSource>());
  final dialect = context.getBean<DataSource>().settings.url.scheme;
  if (dialect.startsWith('sqlite')) {
    return [
      for (final row in await jdbc.queryForMaps('PRAGMA table_info($table)'))
        row['name']! as String,
    ];
  }
  return [
    for (final row in await jdbc.queryForMaps(
      'SELECT column_name FROM information_schema.columns '
      'WHERE table_name = ? AND table_schema = current_schema()',
      [table],
    ))
      row['column_name']! as String,
  ];
}
