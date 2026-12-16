/// The starter's auto-configuration. Applications never import it: the
/// generator finds this file in every dependency and adds its module to
/// the generated application, which is what makes the dependency alone
/// enough. A test that builds a context by hand can name it.
library;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_scheduling/src/config/config.dart';
import 'package:spring_boot_starter_scheduling/src/lock/scheduling_lock_auto_configuration.dart';
import 'package:spring_boot_starter_scheduling/src/scheduling_auto_configuration.dart';

// The auto-configurations this starter builds on (logging, and through it
// spring_boot_dart's), so a test of an application that lists only this starter
// can name them.
export 'package:spring_boot_starter_logging/spring_auto_configuration.dart';

/// The beans that run `@Scheduled` methods: the default `TaskScheduler`,
/// the processor that finds the methods, and the `TaskExecutor` behind
/// `@Async` listeners.
@AutoConfigurationModule()
final BeanModule springBootStarterSchedulingAutoConfiguration = BeanModule(
  'springBootStarterSchedulingAutoConfiguration',
  [...schedulingAutoConfiguration],
  imports: [schedulingProperties],
);

/// The locks of `@Scheduled` (`scheduledTaskLockDecorator`): each run takes
/// the lock of its task from the application's `LockRegistry`, so the
/// servers of an application run each slot once. In the build only with
/// `spring.task.scheduling.lock.enabled: true` (in the configuration
/// without a profile); without it the build has none of their code.
///
/// Registered after the modules that bring a registry (the data starter's,
/// the Supabase starter's), whose names it lists; unknown names are
/// ignored.
@AutoConfigurationModule(
  after: [
    'springBootStarterSchedulingAutoConfiguration',
    'springBootStarterDataLockRegistryAutoConfiguration',
    'springBootStarterSupabaseLockRegistryAutoConfiguration',
  ],
  build: _locks,
)
final BeanModule springBootStarterSchedulingLockAutoConfiguration = BeanModule(
  'springBootStarterSchedulingLockAutoConfiguration',
  schedulingLockAutoConfiguration,
);

/// The registry of `spring.task.scheduling.lock.registry: memory`
/// (`defaultLockRegistry`, this process only). In the build only when the
/// property names `memory`, without a profile or in one (`memory` in a
/// debug profile beside `jdbc` without one: both are built, and the active
/// profile chooses at the start), with the locks.
@AutoConfigurationModule(
  before: ['springBootStarterSchedulingLockAutoConfiguration'],
  build: AutoConfigurationBuild.named(
    'spring.task.scheduling.lock.registry',
    'memory',
    whenMissing: BuildInclusion.never,
    parents: [_locks],
    anyProfile: true,
  ),
)
final BeanModule springBootStarterSchedulingLockMemoryAutoConfiguration =
    BeanModule(
      'springBootStarterSchedulingLockMemoryAutoConfiguration',
      schedulingLockMemoryAutoConfiguration,
    );

const _locks = AutoConfigurationBuild(
  'spring.task.scheduling.lock.enabled',
  whenMissing: BuildInclusion.never,
);
