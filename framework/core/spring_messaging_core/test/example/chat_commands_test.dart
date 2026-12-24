import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../example/example.dart';
import '../spring_gen/example/chat_commands.test.spring.dart';

@SpringBootTest(application: 'example/example.dart')
class ChatCommandsTest() {
  static const Chatter _ann = Chatter('ann');

  static const Chatter _moderator = Chatter('bob', isModerator: true);

  @Autowired()
  late InMemoryChat chat;

  @BeforeEach()
  void forgetWhatWasSaid() => chat.said.clear();

  Future<void> _write(Chatter chatter, String text) => chat.write(
    ChatLine(
      'lobby',
      chatter,
      text,
    ),
  );

  @Test()
  Future<void> aCommandIsAnsweredInItsRoom() async {
    await _write(_ann, '!hello');
    expect(chat.said, ['#lobby: Hello, ann!']);
  }

  @Test()
  Future<void> theWordsOfALineAreTheVariablesOfItsCommand() async {
    await _write(_ann, '!so bob');
    expect(chat.said, ['#lobby: Go and follow bob!']);
  }

  @Test()
  Future<void> aModeratorsCommandIsLeftUnansweredForTheOthers() async {
    await _write(_ann, '!timeout bob 60');
    expect(chat.said, isEmpty);
    await _write(_moderator, '!timeout ann 60');
    expect(chat.said, ['#lobby: ann is quiet for 60 seconds']);
  }

  @Test()
  Future<void> aCommandWrittenWronglyIsAnsweredByTheExceptionHandler() async {
    await _write(_moderator, '!timeout ann soon');
    expect(chat.said, ['#lobby: That is not how the command is written']);
  }
}

void main() => runSpringTests();
