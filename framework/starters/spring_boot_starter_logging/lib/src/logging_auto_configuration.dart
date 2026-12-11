import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/log_appender_beans.dart';
import 'package:spring_boot_starter_logging/src/log_buffer.dart';
import 'package:spring_boot_starter_logging/src/logging_system.dart';
import 'package:spring_boot_starter_logging/src/outputs/async_logging.dart';

const _source = 'package:spring_boot_starter_logging#LoggingAutoConfiguration';

const _enabled = [
  ConditionGroup(_source, [
    ConditionalOnProperty('logging.enabled', matchIfMissing: true),
  ]),
];

/// The bean definitions this starter adds to every application that
/// depends on it.
///
/// - `loggingSystemInitializer`, a [LoggingSystemInitializer]: configures
///   [LoggingSystem.instance] from the `logging.*` properties and installs
///   it before any application bean is created, and uninstalls it when the
///   context closes.
/// - `loggingSystem`: [LoggingSystem.instance], so a bean can inject it to
///   change levels at runtime.
/// - `logBuffer`: its [LogBuffer], so a log screen can inject it.
/// - `logAppenderBeanPostProcessor`, a [LogAppenderBeanPostProcessor]:
///   adds every `LogAppender` bean to the logging system, and removes it
///   when the context closes.
///
/// `logging.enabled=false` leaves all four out, and `SpringLog` keeps its
/// plain output. Applications do not use this list directly; the
/// generator adds it through `springBootStarterLoggingAutoConfiguration`.
final loggingAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<LoggingSystemInitializer>(
    name: 'loggingSystemInitializer',
    types: const [
      LoggingSystemInitializer,
      BeanFactoryPostProcessor,
      PriorityOrdered,
      Ordered,
      DisposableBean,
    ],
    source: _source,
    conditions: _enabled,
    create: (r) =>
        LoggingSystemInitializer(r.dependency<ConfigurableEnvironment>()),
  ),
  BeanDefinition<LoggingSystem>(
    name: 'loggingSystem',
    source: _source,
    conditions: _enabled,
    create: (_) => LoggingSystem.instance,
  ),
  BeanDefinition<LogBuffer>(
    name: 'logBuffer',
    source: _source,
    conditions: _enabled,
    create: (_) => LoggingSystem.instance.buffer,
  ),
  BeanDefinition<LogAppenderBeanPostProcessor>(
    name: 'logAppenderBeanPostProcessor',
    types: const [
      LogAppenderBeanPostProcessor,
      DestructionAwareBeanPostProcessor,
      BeanPostProcessor,
    ],
    source: _source,
    conditions: _enabled,
    create: (r) => LogAppenderBeanPostProcessor(
      null,
      r.provider<BackgroundWorkTracker>(),
    ),
  ),
];

const _asyncSource =
    'package:spring_boot_starter_logging#AsyncLoggingAutoConfiguration';

/// The bean of `logging.async.enabled`: [AsyncLogging], which the
/// `loggingSystemInitializer` asks for to turn on the asynchronous console
/// and file. In the build only when `application.yml` (or
/// `application.properties`) without a profile sets
/// `logging.async.enabled: true`; at run time when the property is true
/// and `logging.enabled` is not false.
final asyncLoggingAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<AsyncLogging>(
    name: AsyncLogging.beanName,
    source: _asyncSource,
    conditions: const [
      ConditionGroup(_asyncSource, [
        ConditionalOnProperty('logging.enabled', matchIfMissing: true),
        ConditionalOnProperty('logging.async.enabled', havingValue: 'true'),
      ]),
    ],
    create: (_) => const AsyncLogging(),
  ),
];
