// The build's check of @Scheduled in pg-cron mode (spring.supabase
// .scheduling.mode: pg-cron in application.yml without a profile): a
// literal schedule pg_cron cannot run fails the build, naming the method
// and the fix, every such method in one report; an expression with
// ${...} is left to the start and the command; without pg-cron mode
// nothing is checked.
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:spring_core_dart_generator/src/supabase/pg_cron_schedules.dart';
import 'package:test/test.dart';

import '../support/placements.dart';
import '../support/spring_builder.dart';

const _pgCron = '''
spring:
  supabase:
    scheduling:
      mode: pg-cron
''';

Future<({bool succeeded, String errors})> _build(
  String source, {
  String? configuration = _pgCron,
}) async {
  final result = await buildPackage({
    'lib/src/beans.dart': scanRoot,
    'lib/src/service.dart': '$starterImports$source',
    'lib/resources/application.yml': ?configuration,
  }, proxyMode: ProxyMode.all);
  return (succeeded: result.succeeded, errors: result.errors.join('\n'));
}

const _jobs = r'''
@Component()
class Jobs {
  @Scheduled(cron: '0 */5 * * * *')
  void report() {}

  @Scheduled(fixedDelay: Duration(minutes: 5))
  void slow() {}

  @Scheduled(cron: '30 0 * * * *')
  void early() {}

  @Scheduled(cron: r'${jobs.cron}')
  void configured() {}

  @Scheduled(fixedRate: Duration(seconds: 30))
  @Scheduled(cron: '0 0 0 * * MON#2')
  void twice() {}
}
''';

void main() {
  test('every schedule pg_cron cannot run, in one report, each naming its '
      'method and the fix', () async {
    final result = await _build(_jobs);
    expect(result.succeeded, isFalse);
    expect(
      result.errors,
      allOf([
        contains('@Scheduled Jobs.slow'),
        contains('fixedDelay'),
        contains('@Scheduled Jobs.early'),
        contains('whole minutes'),
        contains('@Scheduled Jobs.twice'),
        contains('MON#2'),
        contains('spring.supabase.scheduling.mode: pg-cron'),
      ]),
    );
    expect(result.errors, isNot(contains('Jobs.report')));
    expect(result.errors, isNot(contains('Jobs.configured')));
  });

  test('schedules pg_cron can run build', () async {
    final result = await _build(r'''
@Component()
class Jobs {
  @Scheduled(cron: '0 */5 * * * *')
  void report() {}

  @Scheduled(fixedRate: Duration(minutes: 10), zone: 'UTC')
  void refresh() {}

  @Scheduled(cron: r'${jobs.cron}', zone: r'${jobs.zone}')
  void configured() {}

  @Scheduled(cron: '-')
  void off() {}
}
''');
    expect(result.errors, isEmpty);
  });

  test('without pg-cron mode, or with it only in a profile, the build '
      'checks nothing', () async {
    expect((await _build(_jobs, configuration: null)).errors, isEmpty);
    expect(
      (await _build(
        _jobs,
        configuration:
            'spring:\n  supabase:\n    scheduling:\n      mode: timers\n',
      )).errors,
      isEmpty,
    );
  });

  test("the table is the starter's: a cron, a rate, a problem", () {
    expect(
      pgCronScheduleOf('J.m', cron: '0 30 9 * * MON-FRI').expression,
      '30 9 * * 1-5',
    );
    expect(
      pgCronScheduleOf('J.m', fixedRate: const Duration(minutes: 5)).expression,
      '*/5 * * * *',
    );
    expect(
      pgCronScheduleOf('J.m', fixedDelay: const Duration(minutes: 5)).problem,
      contains('@Scheduled J.m'),
    );
  });
}
