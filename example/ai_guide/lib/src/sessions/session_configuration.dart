import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Declarative: where the sessions are kept; the starter makes the
/// `SessionService` on it.
@Configuration()
@Profile(['sessions'])
class SessionConfiguration {
  @Bean()
  SessionRepository sessionRepository() => InMemorySessionRepository();
}
