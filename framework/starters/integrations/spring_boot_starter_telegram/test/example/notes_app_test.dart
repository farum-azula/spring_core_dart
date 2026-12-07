// The example's Mini App endpoints (APP-1, APP-2, APP-5), started as the
// application with the Bot API replaced by a TelegramTester: the requests
// carry init data signed with the test token; without it, 401; the notes
// are the bot's (springBootTest).
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../example/spring_gen/example.spring.dart';

void main() {
  final telegram = TelegramTester();
  final app = springBootTest(
    springApplication,
    properties: {'spring.telegram.bot.token': TelegramTester.token},
    overrides: [BeanOverride<BotApiTransport>(telegram)],
  );

  Map<String, String> signed({User? from}) => {
    'Authorization': 'tma ${telegram.initData(from: from)}',
  };

  test('without init data, 401', () async {
    await app.mockMvc.get('/api/notes').andExpect(status: 401);
    await app.mockMvc
        .get('/api/notes', headers: {'Authorization': 'tma query_id=1'})
        .andExpect(status: 401);
  });

  test("add, list, done, delete: the user's own notes", () async {
    const grace = User(id: 9001, isBot: false, firstName: 'Grace');
    final headers = signed(from: grace);
    await app.mockMvc
        .post('/api/notes', json: {'text': 'milk'}, headers: headers)
        .andExpect(status: 201);
    final listed = (await app.mockMvc.get(
      '/api/notes',
      headers: headers,
    )).response.bodyText;
    expect(listed, contains('"text":"milk"'));
    final id = RegExp(r'"id":(\d+)').firstMatch(listed)![1];
    await app.mockMvc
        .post('/api/notes/$id/done', headers: headers)
        .andExpect(
          status: 200,
          json: {'id': int.parse(id!), 'text': 'milk', 'done': true},
        );
    await app.mockMvc
        .get('/api/notes', headers: signed())
        .andExpect(status: 200, json: <Object?>[]);
    await app.mockMvc
        .delete('/api/notes/$id', headers: headers)
        .andExpect(status: 204);
    await app.mockMvc
        .get('/api/notes', headers: headers)
        .andExpect(status: 200, json: <Object?>[]);
  });

  test('a note the bot saved is in the app', () async {
    const linus = User(id: 9002, isBot: false, firstName: 'Linus');
    await telegram.command('/note from the bot', from: linus);
    await app.mockMvc
        .get('/api/notes', headers: signed(from: linus))
        .andExpect(
          status: 200,
          json: [
            {'id': isA<int>(), 'text': 'from the bot', 'done': false},
          ],
        );
  });

  test('an empty note: 400', () async {
    await app.mockMvc
        .post('/api/notes', json: {'text': ''}, headers: signed())
        .andExpect(status: 400);
  });

  test('/app without the address of the Mini App says so', () async {
    await telegram.command('/app');
    expect(
      telegram.lastMessage?.text,
      "The Mini App's address is not set (TELEGRAM_MINI_APP_URL).",
    );
  });
}
