import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/error_logging/error_logging.spring.dart';

/// The module that logs the failures of the AI observations, at the error
/// level, scanned in this folder: in the build only when
/// `spring.ai.chat.observations.include-error-logging` is `true`.
@ComponentScan()
final BeanModule errorLoggingBeans = $errorLoggingBeans;
