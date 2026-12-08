// The example's notes bot in a @SpringBootTest class, the declarative form
// of notes_bot_test.dart: the TelegramTester replaces the Bot API as a
// @TestBean. The generator turns it into
// test/spring_gen/example/notes_bot_class.test.spring.dart (runSpringTests).
@TestOn('vm')
library;

import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/example/notes_bot_class.test.spring.dart';

@SpringBootTest(
  application: 'example/example.dart',
  properties: {'spring.telegram.bot.token': TelegramTester.token},
)
class NotesBotTest {
  /// Replaces the Bot API: no network, no token.
  @TestBean(type: BotApiTransport)
  final telegram = TelegramTester();

  @Test('/note saves the text after it')
  Future<void> note() async {
    await telegram.command('/note tea');
    expect(telegram.lastMessage?.text, endsWith(': tea'));
  }

  @Test('/ping, from the BotRouter')
  Future<void> ping() async {
    await telegram.command('/ping');
    expect(telegram.lastMessage?.text, 'pong, Ada');
  }

  @Test('a press on Done answers the press')
  Future<void> done() async {
    await telegram.command('/note jam');
    await telegram.command('/list');
    await telegram.press('○ jam');
    expect(telegram.callbackAnswer?.text, 'Done');
  }

  /// The Mini App's endpoints, in memory.
  @Autowired()
  late MockMvc mvc;

  @Test("the Mini App's notes need init data")
  Future<void> miniApp() async {
    await mvc.get('/api/notes').andExpect(status: 401);
    await mvc
        .get(
          '/api/notes',
          headers: {'Authorization': 'tma ${telegram.initData()}'},
        )
        .andExpect(status: 200);
  }

  /// Waits for the albums being collected.
  @Autowired()
  late UpdateDispatcher dispatcher;

  @Test('an album is saved at once')
  Future<void> album() async {
    await telegram.album(2);
    await dispatcher.idle;
    expect(telegram.lastMessage?.text, startsWith('Saved 2 photos as note #'));
  }

  @Test('/donate: the checkout answered')
  Future<void> donate() async {
    await telegram.preCheckout('donation', amount: 5);
    expect(
      telegram.callsOf('answerPreCheckoutQuery').single.parameters['ok'],
      isTrue,
    );
  }
}

void main() => runSpringTests();
