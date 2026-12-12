// What @PostgrestInsert and PostgrestTemplate send: one POST of a JSON
// array, `on_conflict` and `columns` in the query, the resolution of the
// rows already there in the Prefer header; the rows the answer holds are
// what the method returns, and what the entity callbacks after a save
// see. A caller's values only ever travel in the body.
@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';
import 'postgrest_injection_test.dart' show injectionProbes;

const _readingColumns = 'id,sensor,value,unit,taken_at,calibration,recorded_at';

Reading _reading(String id, {String sensor = 'hall', int hour = 0}) => Reading(
  id: id,
  sensor: sensor,
  value: 20.5,
  takenAt: DateTime.utc(2026, 12, 1, hour),
);

Map<String, Object?> _row(String id, {String sensor = 'hall', int hour = 0}) =>
    {
      'id': id,
      'sensor': sensor,
      'value': 20.5,
      'unit': 'celsius',
      'taken_at': DateTime.utc(2026, 12, 1, hour).toIso8601String(),
      'calibration': null,
      'recorded_at': '2026-12-01T00:00:01.000Z',
    };

void main() {
  late MockHttpTransport transport;

  setUp(() => transport = MockHttpTransport());

  Future<void> withApp(
    Future<void> Function(AssertableApplicationContext context) body,
  ) => appRunner(transport).runAsync((context) async {
    expect(context.startupFailure, isNull);
    await body(context);
  });

  Future<void> withReadings(
    Future<void> Function(Readings readings, List<String> written) body,
  ) => withApp(
    (context) => body(
      context.getBean<Readings>(),
      context.getBean<ReadingsWritten>().ids,
    ),
  );

  HttpRequest request(int index) => transport.requests[index];

  Map<String, String> query(int index) => request(index).url.queryParameters;

  String? prefer(int index) => request(index).headers['Prefer'];

  List<Object?> body(int index) =>
      jsonDecode(utf8.decode(request(index).body!)) as List<Object?>;

  void answer(
    String table, {
    Object? json = const <Object?>[],
    int status = 201,
  }) => transport
      .when(HttpMethod.post, '/rest/v1/$table')
      .respond(status, json: json);

  const ignore =
      'return=representation, resolution=ignore-duplicates, missing=default';
  const merge =
      'return=representation, resolution=merge-duplicates, missing=default';

  group('Duplicates.ignore', () {
    test('a list: one POST of every row, on the primary key; the rows '
        'written are returned and saved', () async {
      answer('readings', json: [_row('r2', hour: 1)]);
      await withReadings((readings, written) async {
        final rows = await readings.insertNew([
          _reading('r1', sensor: ' hall '),
          _reading('r2', hour: 1),
        ]);
        expect([for (final row in rows) row.id], ['r2']);
        expect(rows.single.takenAt, DateTime.utc(2026, 12, 1, 1));
        expect(written, ['r2']);
      });
      expect(transport.requests, hasLength(1));
      expect(request(0).method, HttpMethod.post);
      expect(request(0).url.path, '/rest/v1/readings');
      expect(query(0), {'columns': _readingColumns});
      expect(prefer(0), ignore);
      final rows = body(0).cast<Map<String, Object?>>();
      expect([for (final row in rows) row['id']], ['r1', 'r2']);
      expect(rows.first['sensor'], 'hall', reason: 'BeforeConvertCallback');
      expect(rows.first['unit'], 'celsius');
      expect(rows.first['taken_at'], '2026-12-01T00:00:00.000Z');
      expect(rows.first['recorded_at'], isA<String>(), reason: 'auditing');
    });

    test('onConflict names the unique key; Future<int> counts the rows '
        'written', () async {
      answer('readings', json: [_row('r1'), _row('r3', hour: 3)]);
      await withReadings((readings, written) async {
        final count = await readings.insertTaken({
          _reading('r1'),
          _reading('r2', hour: 2),
          _reading('r3', hour: 3),
        });
        expect(count, 2);
        expect(written, ['r1', 'r3']);
      });
      expect(query(0), {
        'on_conflict': 'sensor,taken_at',
        'columns': _readingColumns,
      });
    });

    test('one reading: Future<T?> is null when it was skipped', () async {
      answer('readings');
      await withReadings((readings, written) async {
        expect(await readings.insertOne(_reading('r1')), isNull);
        expect(written, isEmpty);
      });
      expect(body(0), hasLength(1));
      expect(prefer(0), ignore);
    });

    test('one reading: Future<T?> is the row written', () async {
      answer('readings', json: [_row('r1')]);
      await withReadings((readings, written) async {
        final row = await readings.insertOne(_reading('r1'));
        expect(row?.id, 'r1');
        expect(written, ['r1']);
      });
    });

    test('one reading: Future<bool> says whether it was written', () async {
      answer('readings', json: [_row('r1')]);
      await withReadings((readings, _) async {
        expect(await readings.insertIfNew(_reading('r1')), isTrue);
      });
      transport.reset();
      answer('readings');
      await withReadings((readings, _) async {
        expect(await readings.insertIfNew(_reading('r1')), isFalse);
      });
    });

    test('an empty list is no request, and nothing written', () async {
      await withReadings((readings, written) async {
        expect(await readings.insertNew([]), isEmpty);
        expect(await readings.insertTaken(const <Reading>[]), 0);
        await readings.recordAll([]);
        expect(written, isEmpty);
      });
      expect(transport.requests, isEmpty);
    });

    test('a null id is the column default: the rows go without it '
        '(missing=default)', () async {
      transport
          .when(HttpMethod.post, '/rest/v1/tickets')
          .respond(
            201,
            json: [
              {
                'id': 7,
                'title': 'lamp',
                'owner': null,
                'priority': 'low',
                'due_at': null,
                'packaging': null,
              },
            ],
          );
      await withApp((context) async {
        final tickets = await context.getBean<Tickets>().openAll([
          Ticket(title: 'lamp'),
        ]);
        expect(tickets.single.id, 7);
      });
      expect(query(0), {'columns': 'title,owner,priority,due_at,packaging'});
      expect(body(0), [
        {
          'title': 'lamp',
          'owner': null,
          'priority': 'low',
          'due_at': null,
          'packaging': null,
        },
      ]);
    });

    test('a refusal of the database is the store exception, as it '
        'was', () async {
      answer(
        'readings',
        status: 403,
        json: {
          'code': '42501',
          'message':
              'new row violates row-level security policy for table '
              '"readings"',
        },
      );
      await withReadings((readings, written) async {
        await expectLater(
          readings.insertNew([_reading('r1')]),
          throwsA(
            isA<PermissionDeniedDataAccessException>().having(
              (e) => e.message,
              'message',
              isNot(contains('@PostgrestInsert')),
            ),
          ),
        );
        expect(written, isEmpty);
      });
    });

    test(
      'a duplicate of another unique key is a DuplicateKeyException',
      () async {
        answer(
          'readings',
          status: 409,
          json: {
            'code': '23505',
            'message': 'duplicate key value violates unique constraint',
          },
        );
        await withReadings((readings, _) async {
          await expectLater(
            readings.insertNew([_reading('r1')]),
            throwsA(isA<DuplicateKeyException>()),
          );
        });
      },
    );
  });

  group('Duplicates.merge', () {
    test('a list: on the id, merge-duplicates; every row written is '
        'returned and saved', () async {
      answer('readings', json: [_row('r1'), _row('r2', hour: 1)]);
      await withReadings((readings, written) async {
        final rows = await readings.record([
          _reading('r1'),
          _reading('r2', hour: 1),
        ]);
        expect(rows, hasLength(2));
        expect(written, ['r1', 'r2']);
      });
      expect(query(0), {'on_conflict': 'id', 'columns': _readingColumns});
      expect(prefer(0), merge);
    });

    test('one reading, Future<void>', () async {
      answer('readings', json: [_row('r1')]);
      await withReadings((readings, written) async {
        await readings.recordOne(_reading('r1'));
        expect(written, ['r1']);
      });
      expect(body(0), hasLength(1));
      expect(prefer(0), merge);
    });

    test('two rows of one key are refused before any request', () async {
      await withReadings((readings, written) async {
        await expectLater(
          readings.record([_reading('r1'), _reading('r1', hour: 1)]),
          throwsA(
            isA<InvalidDataAccessApiUsageException>().having(
              (e) => e.message,
              'message',
              contains(
                'the rows at 0 and 1 have the same id: a merge cannot '
                'change one row twice in one request',
              ),
            ),
          ),
        );
        expect(written, isEmpty);
      });
      expect(transport.requests, isEmpty);
    });

    test('a row the policies do not let the caller change: the refusal '
        'says what a merge needs', () async {
      answer(
        'archived_readings',
        status: 403,
        json: {
          'code': '42501',
          'message':
              'new row violates row-level security policy (USING '
              'expression) for table "archived_readings"',
        },
      );
      await withApp((context) async {
        await expectLater(
          context.getBean<ArchivedReadings>().rearchive([
            ArchivedReading(
              id: 'r1',
              sensor: 'hall',
              value: 1,
              takenAt: DateTime.utc(2026, 12),
            ),
          ]),
          throwsA(
            isA<PermissionDeniedDataAccessException>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('row-level security policy'),
                contains(
                  '@PostgrestInsert merges: a row already there is updated, '
                  'so the caller needs the grant of update on '
                  'archived_readings and a policy of update',
                ),
                contains('use Duplicates.ignore'),
              ),
            ),
          ),
        );
      });
    });
  });

  group('PostgrestTemplate', () {
    test('insertAll and insert, as a repository method', () async {
      answer('readings', json: [_row('r1')]);
      await withApp((context) async {
        final template = context.getBean<PostgrestTemplate>();
        final rows = await template.insertAll(
          [_reading('r1')],
          onConflict: ['id'],
          duplicates: Duplicates.merge,
        );
        expect(rows.single.id, 'r1');
        expect(await template.insert(_reading('r1')), isNotNull);
        expect(await template.insertAll(<Reading>[]), isEmpty);
        expect(context.getBean<ReadingsWritten>().ids, ['r1', 'r1']);
      });
      expect(transport.requests, hasLength(2));
      expect(query(0), {'on_conflict': 'id', 'columns': _readingColumns});
      expect(prefer(0), merge);
      expect(query(1), {'columns': _readingColumns});
      expect(prefer(1), ignore);
    });

    test('a column the entity does not have fails the Future, before any '
        'request', () async {
      await withApp((context) async {
        final template = context.getBean<PostgrestTemplate>();
        await expectLater(
          template.insertAll([_reading('r1')], onConflict: ['takenAt']),
          throwsA(
            predicate(
              (Object e) => '$e'.contains(
                'names takenAt in onConflict, the property of the column '
                'taken_at: onConflict names columns',
              ),
            ),
          ),
        );
        await expectLater(
          template.insertAll(
            [_reading('r1')],
            onConflict: ['sensor', 'taken_at'],
            duplicates: Duplicates.merge,
          ),
          throwsA(
            predicate(
              (Object e) => '$e'.contains(
                'and the id of Reading (id) is always set',
              ),
            ),
          ),
        );
        await expectLater(
          template.insertAll([_reading('r1')], duplicates: Duplicates.merge),
          throwsA(predicate((Object e) => '$e'.contains('without onConflict'))),
        );
      });
      expect(transport.requests, isEmpty);
    });
  });

  group('injection', () {
    for (final probe in injectionProbes) {
      test('${jsonEncode(probe)} is the value of a column, in the body '
          'only', () async {
        answer('readings');
        await withReadings((readings, _) async {
          await readings.record([_reading(probe, sensor: 'x$probe')]);
        });
        expect(query(0), {'on_conflict': 'id', 'columns': _readingColumns});
        final row = body(0).single! as Map<String, Object?>;
        expect(row['id'], probe);
        expect(row['sensor'], 'x$probe'.trim());
      });
    }

    for (final probe in [
      'id)&select=*',
      'id,user_id',
      'id;drop table readings',
      '"id"',
      ' id',
    ]) {
      test('${jsonEncode(probe)} as onConflict is refused before any '
          'request', () async {
        await withApp((context) async {
          await expectLater(
            context.getBean<PostgrestTemplate>().insertAll(
              [
                _reading('r1'),
              ],
              onConflict: [probe],
            ),
            throwsA(
              predicate(
                (Object e) => '$e'.contains(
                  'names the column $probe in onConflict, which Reading has '
                  'no property for',
                ),
              ),
            ),
          );
        });
        expect(transport.requests, isEmpty);
      });
    }
  });
}
