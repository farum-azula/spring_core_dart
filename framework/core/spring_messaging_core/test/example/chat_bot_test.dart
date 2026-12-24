import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../example/example.dart';
import '../../example/spring_gen/example.spring.dart';

void main() {
  final application = springBootTest(
    springApplication,
    properties: {'spring.main.banner-mode': 'off'},
  );
  late InMemoryChat chat;

  setUp(() => chat = application.getBean<InMemoryChat>()..said.clear());

  Future<void> write(String text) => chat.write(
    ChatLine(
      'lobby',
      const Chatter('ann'),
      text,
    ),
  );

  test(
    'a handler registered in code answers as a mapped method does',
    () async {
      await write('!ping');
      expect(chat.said, ['#lobby: pong']);
    },
  );

  test(
    'a command nobody maps is answered by the mapping of the rest',
    () async {
      await write('!dance');
      expect(chat.said, ['#lobby: No such command: !dance']);
    },
  );

  test('a line that is no command is left unanswered', () async {
    await write('hi all');
    expect(chat.said, isEmpty);
  });
}
