import 'package:spring_boot_starter_logging/src/logging_system.dart';

/// The bean that turns on `logging.async.enabled` for the logging system:
/// the only bean of the starter's module that the build leaves out unless
/// `application.yml` (or `application.properties`) without a profile sets
/// `logging.async.enabled: true`. The `loggingSystemInitializer` asks for
/// it before it installs the system, so a build without it has no code of
/// the asynchronous outputs at all. Applications never use it.
final class AsyncLogging {
  /// The bean.
  const AsyncLogging();

  /// The name of the bean.
  static const beanName = 'asyncLogging';

  /// Turns on the asynchronous console and file of [system]
  /// ([LoggingSystem.asyncEnabled]).
  void enable(LoggingSystem system) => system.asyncEnabled = true;
}
