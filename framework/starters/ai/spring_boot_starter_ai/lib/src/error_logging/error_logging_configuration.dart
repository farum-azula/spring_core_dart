import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';

/// Logs the failures of the AI observations, at the error level, with
/// `spring.ai.chat.observations.include-error-logging: true`: never in
/// production.
///
/// Spring AI (Java): the `errorLoggingObservationHandler` bean of
/// `ChatObservationAutoConfiguration` (with a `Tracer` only).
@Configuration()
@ConditionalOnProperty(
  'spring.ai.chat.observations.include-error-logging',
  havingValue: 'true',
)
class ErrorLoggingConfiguration {
  /// The handler; the application's own replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  ErrorLoggingObservationHandler errorLoggingObservationHandler() =>
      const ErrorLoggingObservationHandler();
}
