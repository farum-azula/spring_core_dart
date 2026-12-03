// The example's notes bot, started as the application with the Bot API
// replaced by a TelegramTester: one test per route (springBootTest).
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../example/spring_gen/example.spring.dart';

void main() {
  final telegram = TelegramTester();
  springBootTest(
    springApplication,
    properties: {'spring.telegram.bot.admins': '42'},
    overrides: [BeanOverride<BotApiTransport>(telegram)],
  );

  setUp(telegram.clear);

  test('/start shows the reply keyboard', () async {
    await telegram.command('/start');
    expect(
      telegram.lastMessage?.text,
      'Send /note <text> to add a note, /list to see them.',
    );
    final markup =
        telegram.callsOf('sendMessage').last.parameters['reply_markup']!
            as Map<String, Object?>;
    expect(markup['keyboard'], hasLength(2));
  });

  test('/note saves the text after it; without one, a hint', () async {
    await telegram.command('/note milk');
    expect(telegram.lastMessage?.text, startsWith('Saved #'));
    expect(telegram.lastMessage?.text, endsWith(': milk'));
    await telegram.command('/note');
    expect(
      telegram.lastMessage?.text,
      'Write the note after the command: /note milk',
    );
  });

  test('/list, then Done and Delete on its buttons', () async {
    await telegram.command('/note bread');
    await telegram.command('/list');
    expect(telegram.lastMessage?.text, 'Your notes:');
    await telegram.press('○ bread');
    expect(telegram.callbackAnswer?.text, 'Done');
    await telegram.press('Delete');
    expect(
      telegram.edits.last.text,
      'Deleted. Send /list to see the rest.',
    );
  });

  test("a press on another user's note is refused", () async {
    await telegram.command('/note eggs');
    await telegram.command('/list');
    const other = User(id: 8, isBot: false, firstName: 'Grace');
    await telegram.press('○ eggs', from: other);
    expect(telegram.callbackAnswer?.parameters, {
      'callback_query_id': isA<String>(),
      'text': 'Not your note',
      'show_alert': true,
    });
  });

  test('the Help button of the reply keyboard', () async {
    await telegram.write('Help');
    expect(
      telegram.lastMessage?.text,
      '/note <text> adds a note, /list shows them.',
    );
  });

  test('a shared contact is noted', () async {
    await telegram.contact('+10000000000', 'Linus');
    expect(telegram.lastMessage?.text, 'Noted the contact of Linus');
  });

  test('/stats answers the admins only', () async {
    await telegram.command('/stats');
    expect(telegram.messages, isEmpty);
    const admin = User(id: 42, isBot: false, firstName: 'Admin');
    await telegram.command('/stats', from: admin);
    expect(telegram.lastMessage?.text, endsWith(' notes'));
  });

  test('/ping and a location, from the BotRouter', () async {
    await telegram.command('/ping');
    expect(telegram.lastMessage?.text, 'pong, Ada');
    await telegram.location(48.85, 2.35);
    expect(telegram.lastMessage?.text, 'You are at 48.85, 2.35');
  });

  test('a group is not the bot’s: nothing answers there', () async {
    await telegram.command(
      '/list',
      chat: const Chat(id: -100, type: 'supergroup'),
    );
    expect(telegram.messages, isEmpty);
  });
}
