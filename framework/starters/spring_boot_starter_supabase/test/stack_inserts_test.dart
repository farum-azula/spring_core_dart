@Tags(['supabase', 'supabase-stack'])
library;

// Level 4, the inserts of @PostgrestInsert and PostgrestTemplate through
// the gateway as a signed-in user with row-level security: the rows
// already there are skipped or merged, overlapping pages sent at once end
// with each row once, a merge into a row the caller may not change is
// refused with what it needs, and a caller's values are only data.
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:test/test.dart';

import 'postgrest_injection_test.dart' show injectionProbes;
import 'stack_support.dart';

void main() {
  group('inserts of @PostgrestInsert', skip: Stack.skip, () {
    late StackApp ada;
    late StackApp bob;

    setUpAll(() async {
      Stack.require();
      ada = await StackApp.start();
      bob = await StackApp.start();
      await ada.signInAsNewUser();
      await bob.signInAsNewUser();
    });

    tearDownAll(() async {
      for (final app in [ada, bob]) {
        for (final table in ['readings', 'archived_readings']) {
          await app.credentials.asServiceRole(
            () => app.rest(
              HttpMethod.delete,
              '/$table',
              query: {'user_id': 'eq.${app.userId}'},
            ),
          );
        }
        await app.close();
      }
    });

    Readings readingsOf(StackApp app) => app.bean<Readings>();

    // [count] readings of a new sensor, an hour apart, with ids of their
    // own; the sensor is the first one's.
    List<Reading> readingsFor(int count, {double value = 20}) {
      final sensor = Stack.unique('sensor');
      return [
        for (var hour = 0; hour < count; hour++)
          Reading(
            id: Stack.unique('r'),
            sensor: sensor,
            value: value + hour,
            takenAt: DateTime.utc(2026, 12, 1, hour),
            calibration: Calibration(by: 'lab', offset: 0.5),
          ),
      ];
    }

    Future<List<Reading>> stored(StackApp app, String sensor) =>
        app.run(() => readingsOf(app).ofSensor(sensor));

    test('ignore: the rows already there are skipped and kept; only the '
        'new ones come back', () async {
      await ada.run(() async {
        final page = readingsFor(3);
        final sensor = page.first.sensor;
        final first = await readingsOf(ada).insertNew(page.sublist(0, 2));
        expect(first, hasLength(2));
        page[0].value = 99;
        final second = await readingsOf(ada).insertNew(page);
        expect([for (final r in second) r.id], [page[2].id]);
        final rows = await stored(ada, sensor);
        expect([for (final r in rows) r.value], [20, 21, 22]);
        expect(rows.first.calibration?.by, 'lab');
        expect(rows.first.unit, Unit.celsius);
        expect(rows.first.recordedAt, isNotNull);
      });
    });

    test('ignore on the unique key: a reading of a sensor at a time taken '
        'is skipped, whatever its id; on the primary key it is a duplicate '
        'of the other key', () async {
      await ada.run(() async {
        final page = readingsFor(2);
        await readingsOf(ada).insertNew(page);
        final again = Reading(
          id: Stack.unique('r'),
          sensor: page.first.sensor,
          value: 50,
          takenAt: page.first.takenAt,
        );
        expect(await readingsOf(ada).insertTaken([again]), 0);
        await expectLater(
          readingsOf(ada).insertIfNew(again),
          throwsA(isA<DuplicateKeyException>()),
        );
        expect(await stored(ada, page.first.sensor), hasLength(2));
      });
    });

    test('merge: the rows already there take the new values, the new rows '
        'are inserted', () async {
      await ada.run(() async {
        final page = readingsFor(2);
        final sensor = page.first.sensor;
        await readingsOf(ada).insertNew([page.first]);
        page.first.value = 30;
        page.first.unit = Unit.kelvin;
        final written = await readingsOf(ada).record(page);
        expect(written, hasLength(2));
        final rows = await stored(ada, sensor);
        expect([for (final r in rows) r.value], [30, 21]);
        expect(rows.first.unit, Unit.kelvin);
        await readingsOf(ada).recordOne(page.first..value = 31);
        expect((await stored(ada, sensor)).first.value, 31);
      });
    });

    test('overlapping pages sent at once end with each row once, and no '
        'failure', () async {
      // A table of one unique key: with a second one, two writers of the
      // same new row may meet on the key they do not name.
      await ada.run(() async {
        final archive = ada.bean<ArchivedReadings>();
        final all = [
          for (var hour = 0; hour < 12; hour++)
            ArchivedReading(
              id: Stack.unique('a'),
              sensor: 'hall',
              value: hour.toDouble(),
              takenAt: DateTime.utc(2026, 12, 1, hour),
            ),
        ];
        final pages = [
          for (var start = 0; start < 10; start += 2)
            all.sublist(start, start + 4 > all.length ? all.length : start + 4),
        ];
        final results = await Future.wait([
          for (final page in pages) archive.archive(page),
        ]);
        final inserted = [
          for (final rows in results)
            for (final row in rows) row.id,
        ];
        expect(inserted, hasLength(all.length));
        expect(inserted.toSet(), {for (final r in all) r.id});
        expect(
          await archive.findAllById([for (final r in all) r.id]),
          hasLength(all.length),
        );
      });
    });

    test('overlapping merges sent at once change each row, and no '
        'failure', () async {
      await ada.run(() async {
        final all = readingsFor(12);
        await readingsOf(ada).insertNew(all);
        for (final reading in all) {
          reading.value += 100;
        }
        await Future.wait([
          for (var start = 0; start < 10; start += 2)
            readingsOf(ada).recordAll(
              all.sublist(
                start,
                start + 4 > all.length ? all.length : start + 4,
              ),
            ),
        ]);
        final rows = await stored(ada, all.first.sensor);
        expect(
          [for (final r in rows) r.value],
          [
            for (final r in all) r.value,
          ],
        );
      });
    });

    group('row-level security', () {
      test("ignore: another user's row is skipped, and stays theirs", () async {
        final page = readingsFor(1);
        await ada.run(() => readingsOf(ada).insertNew(page));
        final taken = await bob.run(
          () => readingsOf(bob).insertNew([
            Reading(
              id: page.first.id,
              sensor: Stack.unique('sensor'),
              value: 0,
              takenAt: DateTime.utc(2026, 12),
            ),
          ]),
        );
        expect(taken, isEmpty);
        expect(await stored(ada, page.first.sensor), hasLength(1));
      });

      test("merge: another user's row is refused with what a merge "
          'needs', () async {
        final page = readingsFor(1);
        await ada.run(() => readingsOf(ada).insertNew(page));
        await bob.run(() async {
          await expectLater(
            readingsOf(bob).record([
              Reading(
                id: page.first.id,
                sensor: page.first.sensor,
                value: -1,
                takenAt: page.first.takenAt,
              ),
            ]),
            throwsA(
              isA<PermissionDeniedDataAccessException>().having(
                (e) => e.message,
                'message',
                allOf(
                  contains('row-level security'),
                  contains('a policy of update that lets it change that row'),
                ),
              ),
            ),
          );
        });
        expect((await stored(ada, page.first.sensor)).single.value, 20);
      });

      test('merge into a table without a policy of update: new rows go in, '
          'a row already there is refused', () async {
        await ada.run(() async {
          final archive = ada.bean<ArchivedReadings>();
          final reading = ArchivedReading(
            id: Stack.unique('a'),
            sensor: 'hall',
            value: 1,
            takenAt: DateTime.utc(2026, 12),
          );
          expect(await archive.rearchive([reading]), hasLength(1));
          expect(await archive.archive([reading]), isEmpty);
          await expectLater(
            archive.rearchive([reading..value = 2]),
            throwsA(
              isA<PermissionDeniedDataAccessException>().having(
                (e) => e.message,
                'message',
                contains('use Duplicates.ignore'),
              ),
            ),
          );
        });
      });
    });

    test('PostgrestTemplate inserts as the repository does', () async {
      await ada.run(() async {
        final template = ada.bean<PostgrestTemplate>();
        final page = readingsFor(2);
        expect(await template.insertAll(page), hasLength(2));
        expect(await template.insert(page.first), isNull);
        final merged = await template.insertAll(
          [page.first..value = 40],
          onConflict: ['id'],
          duplicates: Duplicates.merge,
        );
        expect(merged.single.value, 40);
      });
    });

    test('injection: every probe is the text of a column, and nothing '
        'else changes', () async {
      await ada.run(() async {
        final sensor = Stack.unique('sensor');
        final probes = [
          for (final (index, probe) in injectionProbes.indexed)
            if (probe.trim().isNotEmpty)
              Reading(
                id: '$sensor$probe',
                sensor: '$sensor$probe',
                value: index.toDouble(),
                takenAt: DateTime.utc(2026, 12),
              ),
        ];
        final inserted = await readingsOf(ada).insertNew(probes);
        expect(inserted, hasLength(probes.length));
        final merged = await readingsOf(ada).record(probes);
        expect(merged, hasLength(probes.length));
        for (final probe in probes) {
          final rows = await stored(ada, probe.sensor);
          expect(rows.single.id, probe.id);
        }
      });
    });
  });
}
