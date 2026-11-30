import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// Where the conversations are kept: in memory, until the app closes.
/// With `spring.ai.session.enabled: true` (application.yml) the AI
/// starter makes the `SessionService` bean on this repository; like
/// Spring AI, it makes no repository by itself.
@Configuration()
class SessionConfiguration {
  /// The sessions, in memory.
  @Bean()
  SessionRepository sessionRepository() => InMemorySessionRepository();
}
