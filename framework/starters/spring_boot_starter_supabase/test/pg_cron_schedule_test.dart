@Tags(['supabase'])
library;

// How a @Scheduled becomes a pg_cron schedule (spring.supabase.scheduling
// .mode: pg-cron): every form that has an exact pg_cron equivalent, and an
// error naming the method and the fix for every form that has none. The
// generator checks literal expressions with its own copy of the table,
// which must answer the same.
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_core_dart_generator/src/supabase/pg_cron_schedules.dart'
    as build;
import 'package:test/test.dart';

const _method = 'ReportJobs.nightly';

String _cron(String cron, {String? zone}) =>
    PgCronSchedule.of(_method, cron: cron, zone: zone).expression;

String _rate(Duration rate) =>
    PgCronSchedule.of(_method, fixedRate: rate).expression;

Matcher _fails(List<String> parts) => throwsA(
  isA<PgCronScheduleException>().having(
    (e) => e.toString(),
    'message',
    allOf([
      contains('@Scheduled $_method'),
      contains('spring.supabase.scheduling.mode: pg-cron'),
      for (final part in parts) contains(part),
    ]),
  ),
);

// Every case of the table, the same for the starter and the build.
const _cases = <String, ({String? cron, String? zone, Duration? rate})>{
  'every five minutes': (cron: '0 */5 * * * *', zone: null, rate: null),
  'hourly': (cron: '0 0 * * * *', zone: 'UTC', rate: null),
  'working days': (cron: '0 30 9 * * MON-FRI', zone: null, rate: null),
  'weekend': (cron: '0 0 0 * * SAT-SUN', zone: null, rate: null),
  'last day': (cron: '0 0 12 L * *', zone: null, rate: null),
  'macro': (cron: '@weekly', zone: null, rate: null),
  'seconds': (cron: '*/10 * * * * *', zone: null, rate: null),
  'both days': (cron: '0 0 0 13 * FRI', zone: null, rate: null),
  'nth weekday': (cron: '0 0 0 * * MON#2', zone: null, rate: null),
  'zone': (cron: '0 0 3 * * *', zone: 'Europe/Berlin', rate: null),
  'five fields': (cron: '*/5 * * * *', zone: null, rate: null),
  'rate in seconds': (cron: null, zone: null, rate: Duration(seconds: 15)),
  'rate in minutes': (cron: null, zone: null, rate: Duration(minutes: 10)),
  'rate of 90 seconds': (cron: null, zone: null, rate: Duration(seconds: 90)),
};

void main() {
  group('cron', () {
    test('a second of 0 is dropped: pg_cron has five fields', () {
      expect(_cron('0 */5 * * * *'), '*/5 * * * *');
      expect(_cron('0 0 * * * *'), '0 * * * *');
      expect(_cron('0 0 3 * * *'), '0 3 * * *');
      expect(_cron('0 0 */2 * * *'), '0 */2 * * *');
      expect(_cron('0 0 0 */2 * *'), '0 0 */2 * *');
      expect(_cron('0 0 0 1 */3 *'), '0 0 1 */3 *');
    });

    test('lists, ranges and steps that start elsewhere keep their values', () {
      expect(_cron('0 0,30 * * * *'), '*/30 * * * *');
      expect(_cron('0 5/15 * * * *'), '5,20,35,50 * * * *');
      expect(_cron('0 0 9-17 * * *'), '0 9-17 * * *');
      expect(_cron('0 0 8,12,18 * * *'), '0 8,12,18 * * *');
      expect(_cron('0 0-10/5 * * * *'), '0,5,10 * * * *');
    });

    test('names become numbers, and Sunday is 0 whatever Spring calls it', () {
      expect(_cron('0 30 9 * * MON-FRI'), '30 9 * * 1-5');
      expect(_cron('0 0 0 * * SUN'), '0 0 * * 0');
      expect(_cron('0 0 0 * * 7'), '0 0 * * 0');
      expect(_cron('0 0 0 * * SAT-SUN'), '0 0 * * 0,6');
      expect(_cron('0 0 0 * * MON-SUN'), '0 0 * * *');
      expect(_cron('0 0 0 1 JAN *'), '0 0 1 1 *');
      expect(_cron('0 0 0 1 JUN-AUG *'), '0 0 1 6-8 *');
    });

    test("Spring's every second day of the week (MON, WED, FRI, SUN) is "
        'written out: pg_cron counts */2 from Sunday', () {
      expect(_cron('0 0 0 * * */2'), '0 0 * * 0,1,3,5');
    });

    test(r"? is any day; L alone in the day of month is pg_cron's $", () {
      expect(_cron('0 0 12 ? * MON'), '0 12 * * 1');
      expect(_cron('0 0 12 * * ?'), '0 12 * * *');
      expect(_cron('0 0 12 L * *'), r'0 12 $ * *');
    });

    test('the macros are written out', () {
      expect(_cron('@hourly'), '0 * * * *');
      expect(_cron('@daily'), '0 0 * * *');
      expect(_cron('@midnight'), '0 0 * * *');
      expect(_cron('@weekly'), '0 0 * * 0');
      expect(_cron('@monthly'), '0 0 1 * *');
      expect(_cron('@yearly'), '0 0 1 1 *');
      expect(_cron('@annually'), '0 0 1 1 *');
    });

    test("UTC (or GMT, Z) is pg_cron's zone; no zone is taken as UTC", () {
      expect(_cron('0 0 3 * * *', zone: 'UTC'), '0 3 * * *');
      expect(_cron('0 0 3 * * *', zone: 'GMT'), '0 3 * * *');
      expect(_cron('0 0 3 * * *', zone: 'Z'), '0 3 * * *');
    });

    test('a slot of a cron is a minute', () {
      expect(
        PgCronSchedule.of(_method, cron: '0 */5 * * * *').slot,
        const Duration(minutes: 1),
      );
    });
  });

  group('cron that pg_cron cannot run', () {
    test('a second other than 0', () {
      expect(
        () => _cron('*/10 * * * * *'),
        _fails(['second', 'whole minutes', 'fixedRate']),
      );
      expect(() => _cron('30 0 * * * *'), _fails(['second']));
    });

    test('both day fields restricted: pg_cron takes either, Spring both', () {
      expect(
        () => _cron('0 0 0 13 * FRI'),
        _fails(['day of month', 'day of week', 'either', 'both']),
      );
      expect(() => _cron('0 0 0 L * MON'), _fails(['either']));
    });

    test('the Quartz forms pg_cron lacks', () {
      for (final cron in [
        '0 0 0 L-3 * *',
        '0 0 0 LW * *',
        '0 0 0 15W * *',
        '0 0 0 1,L * *',
        '0 0 0 * * 5L',
        '0 0 0 * * FRIL',
        '0 0 0 * * MON#2',
      ]) {
        expect(() => _cron(cron), _fails(['no pg_cron equivalent']));
      }
    });

    test('a zone other than UTC', () {
      expect(
        () => _cron('0 0 3 * * *', zone: 'Europe/Berlin'),
        _fails(['Europe/Berlin', 'UTC']),
      );
    });

    test('five fields, or a value out of range', () {
      expect(() => _cron('*/5 * * * *'), _fails(['6 fields']));
      expect(() => _cron('0 61 * * * *'), _fails(['minute']));
    });
  });

  group('fixedRate', () {
    test("1 to 59 seconds: pg_cron's interval, a slot of a second", () {
      expect(_rate(const Duration(seconds: 1)), '1 seconds');
      expect(_rate(const Duration(seconds: 15)), '15 seconds');
      expect(_rate(const Duration(seconds: 59)), '59 seconds');
      expect(
        PgCronSchedule.of(
          _method,
          fixedRate: const Duration(seconds: 15),
        ).slot,
        const Duration(seconds: 1),
      );
    });

    test('whole minutes that divide an hour, hours that divide a day', () {
      expect(_rate(const Duration(minutes: 1)), '* * * * *');
      expect(_rate(const Duration(seconds: 60)), '* * * * *');
      expect(_rate(const Duration(minutes: 10)), '*/10 * * * *');
      expect(_rate(const Duration(minutes: 30)), '*/30 * * * *');
      expect(_rate(const Duration(hours: 1)), '0 * * * *');
      expect(_rate(const Duration(hours: 6)), '0 */6 * * *');
      expect(_rate(const Duration(hours: 24)), '0 0 * * *');
    });

    test('any other rate fails, listing the ones that work', () {
      for (final rate in const [
        Duration(seconds: 90),
        Duration(minutes: 7),
        Duration(hours: 5),
        Duration(days: 2),
        Duration(milliseconds: 1500),
      ]) {
        expect(
          () => _rate(rate),
          _fails(['fixedRate', '1 to 59 seconds', 'divide an hour']),
        );
      }
    });
  });

  group('what pg_cron has no counterpart for', () {
    test('fixedDelay counts from the end of a run', () {
      expect(
        () => PgCronSchedule.of(
          _method,
          fixedDelay: const Duration(minutes: 5),
        ),
        _fails(['fixedDelay', 'fixedRate or a cron']),
      );
    });

    test('initialDelay, with a rate or alone (one run)', () {
      expect(
        () => PgCronSchedule.of(
          _method,
          fixedRate: const Duration(minutes: 5),
          initialDelay: const Duration(seconds: 10),
        ),
        _fails(['initialDelay']),
      );
      expect(
        () => PgCronSchedule.of(
          _method,
          initialDelay: const Duration(seconds: 10),
        ),
        _fails(['initialDelay']),
      );
    });
  });

  group('the trigger the processor made', () {
    test('a cron in UTC or local time, a fixed rate', () {
      expect(
        PgCronSchedule.ofTrigger(
          _method,
          CronTrigger(CronExpression.parse('0 */5 * * * *'), utc: true),
        ).expression,
        '*/5 * * * *',
      );
      expect(
        PgCronSchedule.ofTrigger(
          _method,
          CronTrigger(CronExpression.parse('@daily')),
        ).expression,
        '0 0 * * *',
      );
      expect(
        PgCronSchedule.ofTrigger(
          _method,
          PeriodicTrigger(const Duration(seconds: 30), fixedRate: true),
        ).expression,
        '30 seconds',
      );
    });

    test('a fixed delay, an initial delay', () {
      expect(
        () => PgCronSchedule.ofTrigger(
          _method,
          PeriodicTrigger(const Duration(minutes: 1)),
        ),
        _fails(['fixedDelay']),
      );
      expect(
        () => PgCronSchedule.ofTrigger(
          _method,
          PeriodicTrigger(
            const Duration(minutes: 1),
            fixedRate: true,
            initialDelay: const Duration(seconds: 5),
          ),
        ),
        _fails(['initialDelay']),
      );
    });
  });

  test('the build answers every case as the starter does', () {
    for (final MapEntry(key: name, value: (:cron, :zone, :rate))
        in _cases.entries) {
      String starter;
      try {
        starter = PgCronSchedule.of(
          _method,
          cron: cron,
          zone: zone,
          fixedRate: rate,
        ).expression;
      } on PgCronScheduleException catch (error) {
        starter = error.toString();
      }
      final built = build.pgCronScheduleOf(
        _method,
        cron: cron,
        zone: zone,
        fixedRate: rate,
      );
      expect(built.expression ?? built.problem, starter, reason: name);
    }
  });
}
