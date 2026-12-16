// The work beans run on timers is named among what works differently in a
// function, a line for each; on Supabase the line points to pg_cron
// (spring.supabase.scheduling.mode: pg-cron), elsewhere to the platform's
// own cron.
import 'package:spring_boot_starter_edge/spring_boot_starter_edge.dart';
import 'package:test/test.dart';

final class _Timers implements TimerDrivenWork {
  const _Timers();

  @override
  Iterable<String> get timerDrivenWork => const [
    '@Scheduled Reports.nightly (CronTrigger(0 0 3 * * *))',
  ];
}

List<String> _warnings(String runtime) {
  final context = AnnotationConfigApplicationContext(
    [
      BeanModule('app', [
        BeanDefinition<_Timers>(name: 'timers', create: (_) => const _Timers()),
      ]),
    ],
    environment: StandardEnvironment(
      systemEnvironment: {'SPRING_EDGE_RUNTIME': runtime},
    ),
  )..refresh();
  addTearDown(context.close);
  return TimerWorkEdgeWarning(context.beanFactory).warnings(context).toList();
}

void main() {
  test('on Supabase: pg_cron calls the method through '
      'spring.supabase.scheduling.mode: pg-cron', () {
    expect(_warnings('supabase'), [
      allOf(
        startsWith('@Scheduled Reports.nightly'),
        contains('timers do not outlive a request'),
        contains('spring.supabase.scheduling.mode: pg-cron'),
      ),
    ]);
  });

  test("elsewhere: the platform's cron calls an endpoint", () {
    expect(_warnings('cloudflare'), [
      allOf(
        startsWith('@Scheduled Reports.nightly'),
        contains("use the platform's cron"),
        isNot(contains('pg-cron')),
      ),
    ]);
  });
}
