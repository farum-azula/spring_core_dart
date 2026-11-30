// Sessions: a conversation the model remembers across calls.
//
//   dart run bin/main.dart --spring.profiles.active=sessions
//
// A session keeps the conversation's events (its messages) in a
// `SessionRepository`: in memory here (SessionConfiguration), on JDBC with
// `spring.ai.session.repository.jdbc.enabled`. `SessionMemoryAdvisor`
// gives the model the session's history and appends each turn to it; the
// session is the advisor param `SessionMemoryAdvisor.sessionIdContextKey`
// (Assistant).
import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:ai_guide/src/sessions/assistant.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
@Profile(['sessions'])
@Log()
class SessionsChapter implements ApplicationRunner {
  SessionsChapter(this.assistant, this.sessions, this.chatModel);

  final Assistant assistant;
  final SessionService sessions;
  final ChatModel chatModel;

  @override
  Future<void> run(ApplicationArguments args) async {
    await sessions.create(CreateSessionRequest(id: 'ann'));

    final first = await assistant.say(
      'ann',
      'Hi, my name is Ann. I love sea stories.',
    );
    log.info('Two turns of one session, the first: $first');
    final second = await assistant.say(
      'ann',
      'What is my name, and what do I like?',
    );
    log.info('the second: $second');

    for (final message in await sessions.getMessages('ann')) {
      log.info(
        'The session kept ${message.messageType.name}: ${message.text}',
      );
    }

    // Programmatic: a session service of its own, made in code.
    final own = DefaultSessionService(InMemorySessionRepository());
    await own.create(CreateSessionRequest(id: 'bob'));
    final chat = ChatClient.builder(
      chatModel,
    ).defaultAdvisors([SessionMemoryAdvisor(own)]).build();
    final name = await chat
        .prompt('What is my name?')
        .advisors(
          [],
          params: {SessionMemoryAdvisor.sessionIdContextKey: 'bob'},
        )
        .call()
        .content();
    log.info('A service made in code, a new session knows nothing: $name');
  }
}
