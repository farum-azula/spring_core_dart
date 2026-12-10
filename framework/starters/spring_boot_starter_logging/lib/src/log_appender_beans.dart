import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/appenders.dart';
import 'package:spring_boot_starter_logging/src/logging_system.dart';

/// Adds every `LogAppender` bean to the logging system as it is created,
/// and removes and closes it as its context closes: an appender declared
/// with `@Component()` (or a `@Bean` method) needs no
/// `LoggingSystem.addAppender` call. The starter registers it as
/// `logAppenderBeanPostProcessor`; applications never use it.
///
/// The starter's own outputs (the console, the `logBuffer` bean, the
/// file) and an appender added already are left as they are.
final class LogAppenderBeanPostProcessor
    extends DestructionAwareBeanPostProcessor {
  /// The post-processor of [system] ([LoggingSystem.instance] by default).
  LogAppenderBeanPostProcessor([LoggingSystem? system])
    : system = system ?? LoggingSystem.instance;

  /// The logging system the appender beans are added to.
  final LoggingSystem system;

  bool _ownedBySystem(LogAppender appender) =>
      identical(appender, system.console) ||
      identical(appender, system.buffer) ||
      identical(appender, system.file);

  @override
  Object postProcessAfterInitialization(Object bean, String beanName) {
    if (bean is LogAppender &&
        !_ownedBySystem(bean) &&
        !system.appenders.contains(bean)) {
      system.addAppender(bean);
    }
    return bean;
  }

  @override
  bool requiresDestruction(Object bean) =>
      bean is LogAppender && !_ownedBySystem(bean);

  @override
  void postProcessBeforeDestruction(Object bean, String beanName) {
    if (bean is LogAppender) {
      system.removeAppender(bean);
    }
  }
}
