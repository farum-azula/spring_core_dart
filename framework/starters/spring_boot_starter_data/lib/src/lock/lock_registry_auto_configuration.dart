import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/jdbc/data_source.dart';
import 'package:spring_boot_starter_data/src/lock/jdbc_lock_registry.dart';
import 'package:spring_boot_starter_data/src/lock/jdbc_lock_registry_schema_initializer.dart';
import 'package:spring_boot_starter_data/src/properties/data_properties.dart';
import 'package:spring_boot_starter_data/src/properties_binding.dart';

const _source =
    'package:spring_boot_starter_data#LockRegistryAutoConfiguration';

/// The registry of `spring.task.scheduling.lock.registry: jdbc`, in the
/// build only when the property names it (and the locks of `@Scheduled`
/// are on), registered only then too (`ConditionalOnLockRegistry`):
///
/// - `jdbcLockRegistrySchemaInitializer`, the table
///   `spring.data.jdbc.lock-registry.table` on the primary `DataSource`,
///   created as `spring.data.jdbc.lock-registry.initialize-schema` says and
///   checked at the start;
/// - `jdbcLockRegistry`, the [JdbcLockRegistry] on it; the application's
///   [LockRegistryStatements] beans come before the built-in SQL.
///
/// An application's own `LockRegistry` bean replaces both. Without a
/// primary `DataSource` the start fails naming `spring.datasource.url`.
final lockRegistryAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<JdbcLockRegistrySchemaInitializer>(
    name: 'jdbcLockRegistrySchemaInitializer',
    types: const [JdbcLockRegistrySchemaInitializer, InitializingBean],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.jdbcLockRegistrySchemaInitializer', [
        ConditionalOnLockRegistry('jdbc'),
        ConditionalOnMissingBean(JdbcLockRegistrySchemaInitializer),
      ]),
    ],
    create: (r) {
      final properties = _properties(r);
      return JdbcLockRegistrySchemaInitializer(
        _dataSource(r),
        mode: properties.initializeSchema,
        table: properties.table,
        statements:
            r.optionalDependencyList<LockRegistryStatements>() ??
            const <LockRegistryStatements>[],
      );
    },
  ),
  BeanDefinition<JdbcLockRegistry>(
    name: 'jdbcLockRegistry',
    types: const [JdbcLockRegistry, LockRegistry],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.jdbcLockRegistry', [
        ConditionalOnLockRegistry('jdbc'),
      ]),
    ],
    create: (r) => JdbcLockRegistry(
      _dataSource(r),
      table: _properties(r).table,
      schemaInitializer: r
          .optionalDependency<JdbcLockRegistrySchemaInitializer>(),
      statements:
          r.optionalDependencyList<LockRegistryStatements>() ??
          const <LockRegistryStatements>[],
    ),
  ),
];

DataJdbcLockRegistryProperties _properties(DependencyResolver r) =>
    bindSettings<DataJdbcProperties>(
      r.dependency<Environment>(),
      'spring.data.jdbc',
      fallback: const DataJdbcProperties(),
    ).lockRegistry;

DataSource _dataSource(DependencyResolver r) =>
    r.optionalDependency<DataSource>() ??
    (throw StateError(
      '${ConditionalOnLockRegistry.registryProperty} is jdbc, which keeps '
      'the locks in a table of the primary DataSource, and the application '
      'has none: set spring.datasource.url (or declare a DataSource bean), '
      'or name another registry',
    ));
