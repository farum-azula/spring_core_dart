// A scheduler whose @Scheduled tasks are run from outside the process (a
// database's cron calling an endpoint): it receives every task with its
// definition, already wrapped by the decorators, and starts no timer; the
// locks of @Scheduled leave its tasks to it, and the warnings about work
// on timers leave them out.
import 'package:spring_boot_starter_scheduling/spring_auto_configuration.dart';
import 'package:spring_boot_starter_scheduling/spring_boot_starter_scheduling.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

/// The scheduler of a test: it keeps what it is given, and refuses any
/// other schedule, as a scheduler without timers does.
final class OutsideScheduler implements ExternallyTriggeredScheduler {
  final registered = <ScheduledTaskDefinition, ScheduledFunction>{};

  @override
  DateTime now() => DateTime.utc(2026);

  @override
  ScheduledTask register(ScheduledFunction run, ScheduledTaskDefinition task) {
    registered[task] = run;
    return _Task(task.name, task.trigger);
  }

  @override
  ScheduledTask schedule(
    ScheduledFunction task,
    Trigger trigger, {
    String? name,
  }) => throw StateError('no timers here');

  @override
  ScheduledTask scheduleAt(
    ScheduledFunction task,
    DateTime startTime, {
    String? name,
  }) => throw StateError('no timers here');

  @override
  ScheduledTask scheduleAtFixedRate(
    ScheduledFunction task,
    Duration period, {
    Duration initialDelay = Duration.zero,
    String? name,
  }) => throw StateError('no timers here');

  @override
  ScheduledTask scheduleWithFixedDelay(
    ScheduledFunction task,
    Duration delay, {
    Duration initialDelay = Duration.zero,
    String? name,
  }) => throw StateError('no timers here');
}

final class _Task implements ScheduledTask {
  _Task(this.name, this.trigger);

  @override
  final String name;

  @override
  final Trigger trigger;

  @override
  DateTime? get nextExecution => null;

  @override
  int get runs => 0;

  @override
  bool isCancelled = false;

  @override
  void cancel() => isCancelled = true;
}

class Jobs {
  final calls = <String>[];

  void report() => calls.add('report');
}

/// Wraps every run with a mark, so a test sees it was applied.
final class MarkingDecorator implements ScheduledTaskDecorator {
  final marks = <String>[];

  @override
  ScheduledFunction decorate(
    ScheduledFunction run,
    ScheduledTaskDefinition task,
  ) => () {
    marks.add(task.id);
    return run();
  };
}

/// A registry that records the keys asked for.
final class KeysRegistry implements LockRegistry {
  final keys = <String>[];
  final DefaultLockRegistry _delegate = DefaultLockRegistry();

  @override
  DistributedLock obtain(String key) {
    keys.add(key);
    return _delegate.obtain(key);
  }
}

void main() {
  late Jobs jobs;
  late OutsideScheduler scheduler;

  setUp(() {
    jobs = Jobs();
    scheduler = OutsideScheduler();
  });

  ApplicationContextRunner runner({
    List<BeanDefinition<Object>> more = const [],
    List<String> properties = const [],
  }) => const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterSchedulingAutoConfiguration)
      .withAutoConfiguration(springBootStarterSchedulingLockAutoConfiguration)
      .withUserConfiguration(
        BeanModule('app', [
          BeanDefinition<TaskScheduler>(
            name: 'taskScheduler',
            types: const [TaskScheduler, ExternallyTriggeredScheduler],
            create: (_) => scheduler,
          ),
          BeanDefinition<Jobs>(
            name: 'jobs',
            create: (_) => jobs,
            annotatedMethods: [
              IntrospectedMethod<Jobs>(
                'report',
                invoke: (bean, arguments) =>
                    Function.apply(bean.report, arguments),
                annotations: const [
                  Scheduled(cron: '0 */5 * * * *', zone: 'UTC'),
                ],
              ),
            ],
          ),
          ...more,
        ]),
      )
      .withPropertyValues(properties);

  test('every @Scheduled task goes to the scheduler with its definition, '
      'and no timer starts', () async {
    await runner().runAsync((context) async {
      expect(context.startupFailure, isNull);
      final [task] = scheduler.registered.keys.toList();
      expect(task.id, 'jobs.report');
      expect(task.name, 'Jobs.report');
      expect(task.beanName, 'jobs');
      expect(task.methodName, 'report');
      expect(task.trigger, isA<CronTrigger>());
      expect(task.scheduler, same(scheduler));
      final processor = context.getBean<ScheduledAnnotationBeanPostProcessor>();
      expect(processor.scheduledTasks.single.name, 'Jobs.report');
      expect(jobs.calls, isEmpty);
      // The scheduler runs the method when the outside asks.
      await scheduler.registered.values.single();
      expect(jobs.calls, ['report']);
    });
  });

  test('the decorators wrap the run the scheduler receives', () async {
    final marking = MarkingDecorator();
    await runner(
      more: [
        BeanDefinition<ScheduledTaskDecorator>(
          name: 'marking',
          create: (_) => marking,
        ),
      ],
    ).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await scheduler.registered.values.single();
      expect(marking.marks, ['jobs.report']);
      expect(jobs.calls, ['report']);
    });
  });

  test('the locks of @Scheduled leave a task of such a scheduler to it: '
      'it guards its runs itself', () async {
    final registry = KeysRegistry();
    await runner(
      more: [
        BeanDefinition<LockRegistry>(
          name: 'lockRegistry',
          create: (_) => registry,
        ),
      ],
      properties: ['spring.task.scheduling.lock.enabled=true'],
    ).runAsync((context) async {
      expect(context.startupFailure, isNull);
      expect(context.containsBean('scheduledTaskLockDecorator'), isTrue);
      await scheduler.registered.values.single();
      await scheduler.registered.values.single();
      expect(jobs.calls, ['report', 'report']);
    });
    expect(registry.keys, isEmpty);
  });

  test('its tasks are no work on timers', () async {
    await runner().runAsync((context) async {
      expect(context.startupFailure, isNull);
      final processor = context.getBean<ScheduledAnnotationBeanPostProcessor>();
      expect(processor.timerDrivenWork, isEmpty);
    });
  });

  test('the same decorator wraps a task on timers as before', () {
    final lock = ScheduledTaskLockDecorator(KeysRegistry());
    void run() {}
    final timers = TimerTaskScheduler();
    addTearDown(timers.shutdown);
    final wrapped = lock.decorate(
      run,
      ScheduledTaskDefinition(
        id: 'jobs.report',
        name: 'Jobs.report',
        beanName: 'jobs',
        methodName: 'report',
        trigger: PeriodicTrigger(const Duration(minutes: 1)),
        scheduler: timers,
      ),
    );
    expect(wrapped, isNot(same(run)));
    final outside = lock.decorate(
      run,
      ScheduledTaskDefinition(
        id: 'jobs.report',
        name: 'Jobs.report',
        beanName: 'jobs',
        methodName: 'report',
        trigger: PeriodicTrigger(const Duration(minutes: 1)),
        scheduler: scheduler,
      ),
    );
    expect(outside, same(run));
  });
}
