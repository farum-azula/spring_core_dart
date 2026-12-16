import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_scheduling/src/config/scheduling_properties.dart';
import 'package:spring_boot_starter_scheduling/src/lock/scheduled_task_lock_decorator.dart';
import 'package:spring_boot_starter_scheduling/src/scheduled_task_decorator.dart';
import 'package:spring_boot_starter_scheduling/src/scheduling_auto_configuration.dart'
    show scheduledTaskLockDecoratorName;

const _source =
    'package:spring_boot_starter_scheduling#SchedulingLockAutoConfiguration';

const _log = SpringLog('spring.scheduling.lock');

/// The locks of `@Scheduled` (`spring.task.scheduling.lock.*`), in the
/// build only with `spring.task.scheduling.lock.enabled: true`:
///
/// - `scheduledTaskLockDecorator`, a [ScheduledTaskLockDecorator] on the
///   application's `LockRegistry` with
///   `spring.task.scheduling.lock.max-hold`, unless scheduling is off or a
///   profile sets the switch to `false`.
///
/// The registry is the application's own `LockRegistry` bean, else the
/// one `spring.task.scheduling.lock.registry` names, which its starter
/// registers (`ConditionalOnLockRegistry`). Without either the start
/// fails naming the property; so does a name nothing registers, and a
/// `max-hold` that is not positive.
final schedulingLockAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<ScheduledTaskLockDecorator>(
    name: scheduledTaskLockDecoratorName,
    types: const [ScheduledTaskLockDecorator, ScheduledTaskDecorator],
    source: _source,
    conditions: const [
      ConditionGroup(_source, [
        ConditionalOnProperty(
          'spring.task.scheduling.enabled',
          matchIfMissing: true,
        ),
        ConditionalOnProperty(
          ConditionalOnLockRegistry.enabledProperty,
          havingValue: 'true',
        ),
      ]),
    ],
    create: (r) {
      final lock = r.dependency<SchedulingProperties>().lock;
      if (lock.maxHold <= Duration.zero) {
        throw StateError(
          'spring.task.scheduling.lock.max-hold must be positive, it is '
          '${lock.maxHold}: it is the longest lease of the lock of a '
          '@Scheduled run (default 10m)',
        );
      }
      return ScheduledTaskLockDecorator(
        _registry(r, lock.registry),
        maxHold: lock.maxHold,
      );
    },
  ),
];

/// The registry of `spring.task.scheduling.lock.registry: memory`, in the
/// build only when the property names it (and with the locks):
///
/// - `defaultLockRegistry`, a [DefaultLockRegistry]: the locks hold only
///   within this process, which a line at the start says.
final schedulingLockMemoryAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<DefaultLockRegistry>(
    name: 'defaultLockRegistry',
    types: const [DefaultLockRegistry, LockRegistry],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.defaultLockRegistry', [
        ConditionalOnLockRegistry('memory'),
      ]),
    ],
    create: (_) {
      _log.info(
        'The locks of @Scheduled hold only within this process '
        '(spring.task.scheduling.lock.registry=memory): every other server '
        'of the application runs the tasks too. Name a shared registry '
        '(jdbc, supabase) when several run',
      );
      return DefaultLockRegistry();
    },
  ),
];

// The application's LockRegistry, or the one the property asked for; an
// error naming the property when there is none.
LockRegistry _registry(DependencyResolver r, String? asked) {
  if (r.getBeanNamesForType(LockRegistry).isNotEmpty) {
    return r.dependency<LockRegistry>();
  }
  const property = ConditionalOnLockRegistry.registryProperty;
  final name = asked?.trim() ?? '';
  if (name.isEmpty) {
    throw StateError(
      '${ConditionalOnLockRegistry.enabledProperty} is true, but the locks '
      'of @Scheduled have no LockRegistry: set $property to jdbc (a table of '
      'the primary DataSource), supabase, or memory (this process only), '
      'or declare a bean that implements LockRegistry',
    );
  }
  throw StateError(
    "$property is '$name', but no LockRegistry bean provides it: add the "
    "dependency that registers the '$name' registry, name one the "
    'application has (jdbc, supabase, memory), or declare a bean that '
    'implements LockRegistry. A built-in registry is in the build only '
    'when the property names it in application.yml or application.properties '
    'without a profile (run build_runner after changing it)',
  );
}
