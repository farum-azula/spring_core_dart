import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/session/session_repository.dart';
import 'package:spring_boot_starter_ai/src/session/session_service.dart';
import 'package:spring_boot_starter_ai/src/session_autoconfigure/session_properties.dart';

/// The `SessionService` on the application's single `SessionRepository`
/// bean (an `InMemorySessionRepository`, a JDBC one, its own), set from
/// `spring.ai.session.*` and wrapped by every `SessionServiceDecorator`
/// bean in order; an application's own `SessionService` replaces it.
///
/// Spring AI (Java): `SessionServiceAutoConfiguration`.
@Configuration()
@ConditionalOnProperty('spring.ai.session.enabled', havingValue: 'true')
class SessionServiceConfiguration {
  /// The service.
  @Bean()
  @ConditionalOnSingleCandidate(SessionRepository)
  @ConditionalOnMissingBean()
  SessionService sessionService(
    SessionRepository repository,
    SessionProperties properties,
    List<SessionServiceDecorator>? decorators,
  ) {
    SessionService service = DefaultSessionService(
      repository,
      defaultTimeToLive: properties.timeToLive,
      allowSystemMessages: properties.allowSystemMessages,
    );
    for (final decorator in decorators ?? const <SessionServiceDecorator>[]) {
      service = decorator.decorate(service);
    }
    return service;
  }
}
