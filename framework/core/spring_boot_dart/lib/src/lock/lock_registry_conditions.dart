import 'package:spring_core_dart/spring_core_dart.dart';

/// Registers a `LockRegistry` bean when it is the one the locks of
/// `@Scheduled` asked for: how a starter or a library offers its registry,
/// and how the framework's own are chosen.
///
/// It matches when
///
/// - `spring.task.scheduling.lock.enabled` is `true`,
/// - `spring.task.scheduling.lock.registry` is [name] (ignoring case), and
/// - no [LockRegistry] is registered yet: a bean of the application is
///   registered before every starter's, and wins.
///
/// The built-in names: `jdbc` (the data starter's `JdbcLockRegistry` on
/// the primary `DataSource`), `memory` (the scheduling starter's
/// `DefaultLockRegistry`, this process only) and `supabase` (the Supabase
/// starter's). A library offers another the same way, its module in the
/// build only when the property names it:
///
/// ```dart
/// @AutoConfigurationModule(
///   build: AutoConfigurationBuild.named(
///     'spring.task.scheduling.lock.registry',
///     'redis',
///     whenMissing: BuildInclusion.never,
///   ),
/// )
/// final BeanModule redisLocks = BeanModule('redisLocks', [
///   BeanDefinition<RedisLockRegistry>(
///     name: 'redisLockRegistry',
///     types: const [RedisLockRegistry, LockRegistry],
///     conditions: const [
///       ConditionGroup('redisLockRegistry', [
///         ConditionalOnLockRegistry('redis'),
///       ]),
///     ],
///     create: (r) => RedisLockRegistry(r.dependency<RedisClient>()),
///   ),
/// ]);
/// ```
///
/// When nothing registers a registry for the name, the scheduling starter
/// stops the start naming the property.
///
/// Spring Boot has none: Spring Integration's `LockRegistry` is a bean the
/// application declares. Spring Boot chooses a `CacheManager` by
/// `spring.cache.type` the same way.
final class ConditionalOnLockRegistry implements ConfigurationCondition {
  /// The condition of the registry called [name].
  const ConditionalOnLockRegistry(this.name);

  /// The value of `spring.task.scheduling.lock.registry` that asks for this
  /// registry.
  final String name;

  /// Whether the locks of `@Scheduled` are on.
  static const enabledProperty = 'spring.task.scheduling.lock.enabled';

  /// The property that names the registry.
  static const registryProperty = 'spring.task.scheduling.lock.registry';

  /// Decided when the bean definitions are registered, so that it sees
  /// the registries of the modules before.
  @override
  ConfigurationPhase get configurationPhase => ConfigurationPhase.registerBean;

  @override
  bool matches(ConditionContext context) {
    final environment = context.environment;
    final enabled = environment.getProperty(enabledProperty);
    if (enabled?.trim().toLowerCase() != 'true') {
      return false;
    }
    final asked = environment.getProperty(registryProperty)?.trim();
    if (asked == null || asked.toLowerCase() != name.toLowerCase()) {
      return false;
    }
    return context.beanFactory.getBeanNamesForType(LockRegistry).isEmpty;
  }

  @override
  String toString() => '@ConditionalOnLockRegistry ($name)';
}
