import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/appenders.dart';
import 'package:spring_boot_starter_logging/src/batch_log_appender.dart';
import 'package:spring_boot_starter_logging/src/logging_system.dart';

/// Adds every `LogAppender` bean to the logging system as it is created,
/// and removes and closes it as its context closes: an appender declared
/// with `@Component()` (or a `@Bean` method) needs no
/// `LoggingSystem.addAppender` call. The starter registers it as
/// `logAppenderBeanPostProcessor`; applications never use it.
///
/// A `BatchLogAppender` bean also gets the context's
/// `BackgroundWorkTracker` bean (the only or primary one, when there is
/// one) as its `workTracker`, so a function stays alive until the records
/// that wait are written.
///
/// The starter's own outputs (the console, the `logBuffer` bean, the
/// file) and an appender added already are left as they are.
final class LogAppenderBeanPostProcessor
    extends DestructionAwareBeanPostProcessor {
  /// The post-processor of [system] ([LoggingSystem.instance] by default).
  LogAppenderBeanPostProcessor([
    LoggingSystem? system,
    ObjectProvider<BackgroundWorkTracker>? workTracker,
  ]) : system = system ?? LoggingSystem.instance,
       _workTracker = workTracker;

  final ObjectProvider<BackgroundWorkTracker>? _workTracker;

  /// The logging system the appender beans are added to.
  final LoggingSystem system;

  bool _ownedBySystem(LogAppender appender) =>
      identical(appender, system.console) ||
      identical(appender, system.buffer) ||
      identical(appender, system.file);

  @override
  Object postProcessAfterInitialization(Object bean, String beanName) {
    if (bean is BatchLogAppender) {
      if (_workTracker?.getIfUnique() case final tracker?) {
        bean.workTracker = tracker;
      }
    }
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
