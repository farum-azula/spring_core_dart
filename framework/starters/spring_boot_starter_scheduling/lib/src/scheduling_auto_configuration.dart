import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_scheduling/src/config/scheduling_properties.dart';
import 'package:spring_boot_starter_scheduling/src/scheduled_annotation_bean_post_processor.dart';
import 'package:spring_boot_starter_scheduling/src/scheduled_task_decorator.dart';
import 'package:spring_boot_starter_scheduling/src/task_scheduler.dart';

const _source =
    'package:spring_boot_starter_scheduling#SchedulingAutoConfiguration';

const _enabled = ConditionalOnProperty(
  'spring.task.scheduling.enabled',
  matchIfMissing: true,
);

/// The bean definitions this starter adds to every application that
/// depends on it. Applications do not use the list directly; the
/// generator adds it through `springBootStarterSchedulingAutoConfiguration`.
///
/// - `taskScheduler`, a [TimerTaskScheduler], unless the application
///   declares its own [TaskScheduler]. It reads the shutdown properties
///   below and uses the only or primary `ErrorHandler` bean.
/// - `scheduledAnnotationBeanPostProcessor`, the
///   [ScheduledAnnotationBeanPostProcessor] that finds `@Scheduled`
///   methods and runs them, wrapped by the [ScheduledTaskDecorator] beans.
///   With `spring.task.scheduling.lock.enabled=true` and the locks' module
///   not in the build (the switch set only in a profile), it stops the
///   start: the runs would go on without their locks.
/// - `applicationTaskExecutor` (alias `taskExecutor`), a
///   [SimpleAsyncTaskExecutor], unless the application declares a
///   [TaskExecutor]; having one turns `@Async` event listeners on, as
///   Spring Boot's `TaskExecutionAutoConfiguration` does.
///
/// Spring Boot schedules only with `@EnableScheduling`; here the
/// dependency is enough. `spring.task.scheduling.enabled=false` switches
/// scheduling off, which keeps tests deterministic: no scheduler and no
/// tasks; the executor stays. With
/// `spring.task.scheduling.shutdown.await-termination=true` the context's
/// `closeAsync()` waits for the runs going on, at most
/// `spring.task.scheduling.shutdown.await-termination-period`.
///
/// ```properties
/// spring.task.scheduling.enabled=false
/// spring.task.scheduling.shutdown.await-termination=true
/// spring.task.scheduling.shutdown.await-termination-period=30s
/// ```
final schedulingAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<TaskExecutor>(
    name: 'applicationTaskExecutor',
    // A @Bean method: its bean conditions are decided when it is read.
    factoryMethodName: 'applicationTaskExecutor',
    aliases: const [
      AnnotationConfigApplicationContext.defaultTaskExecutorBeanName,
    ],
    types: const [TaskExecutor, SimpleAsyncTaskExecutor],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.applicationTaskExecutor', [
        ConditionalOnMissingBean(TaskExecutor),
      ]),
    ],
    create: (_) => SimpleAsyncTaskExecutor(),
  ),
  BeanDefinition<TaskScheduler>(
    name: 'taskScheduler',
    // A @Bean method: its bean conditions are decided when it is read.
    factoryMethodName: 'taskScheduler',
    types: const [TaskScheduler, TimerTaskScheduler, DisposableBean],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.taskScheduler', [
        _enabled,
        ConditionalOnMissingBean(TaskScheduler),
      ]),
    ],
    create: (r) {
      // Spring Boot's TaskSchedulingProperties.Shutdown.
      final shutdown = r.dependency<SchedulingProperties>().shutdown;
      return TimerTaskScheduler(
        awaitTermination: shutdown.awaitTermination,
        awaitTerminationPeriod: shutdown.awaitTerminationPeriod,
        // The only (or primary) ErrorHandler bean; none when ambiguous.
        errorHandler: r.provider<ErrorHandler>().getIfUnique(),
      );
    },
  ),
  BeanDefinition<ScheduledAnnotationBeanPostProcessor>(
    name: 'scheduledAnnotationBeanPostProcessor',
    types: const [
      ScheduledAnnotationBeanPostProcessor,
      BeanPostProcessor,
      BeanFactoryAware,
      SmartLifecycle,
      Lifecycle,
      DisposableBean,
    ],
    source: _source,
    conditions: const [
      ConditionGroup(_source, [_enabled]),
    ],
    // The scheduler and the properties on first use, not when the
    // post-processor is made: they would be made before the other
    // post-processors, which would skip them.
    create: (r) {
      final environment = r.dependency<Environment>();
      _checkLocksInBuild(environment, r);
      final decorators = r.provider<ScheduledTaskDecorator>();
      return ScheduledAnnotationBeanPostProcessor.lazy(
        // Like Spring: the only TaskScheduler, the primary one, or the one
        // named `taskScheduler` (others are picked with
        // @Scheduled(scheduler:)).
        r.lazyDependency<TaskScheduler>(name: 'taskScheduler'),
        environment,
        isolates: () => r.dependency<SchedulingProperties>().isolates,
        decorators: decorators.orderedList,
      );
    },
  ),
];

/// The name of the bean that puts the locks around the `@Scheduled` runs,
/// which the locks' module registers.
const scheduledTaskLockDecoratorName = 'scheduledTaskLockDecorator';

// `spring.task.scheduling.lock.enabled=true` at run time without the locks'
// module, which only a build with the switch set has: the runs would go
// on without a lock on every server.
void _checkLocksInBuild(Environment environment, BeanFactory beans) {
  final enabled = environment.getProperty(
    'spring.task.scheduling.lock.enabled',
  );
  if (enabled?.trim().toLowerCase() != 'true' ||
      beans.containsBean(scheduledTaskLockDecoratorName)) {
    return;
  }
  throw StateError(
    'spring.task.scheduling.lock.enabled is true, but the locks of '
    '@Scheduled are not in this build, so every server would run every '
    'task: the generator puts them in only when the switch is set in '
    'application.yml or application.properties without a profile. Set '
    'spring.task.scheduling.lock.enabled: true there and run build_runner '
    'again (a profile may still set it to false)',
  );
}
