// The Mini App and Spring Security in one application (the generated
// Customizer<HttpSecurity>): a request with Telegram's init data reaches
// its endpoint as the Telegram user, a POST too (no CSRF token: the
// credentials are a header), one without init data or with forged ones
// is 401, and the site's own pages keep their login.
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/main.spring.dart';

void main() {
  final telegram = TelegramTester();
  final app = springBootTest(
    springApplication,
    overrides: [BeanOverride<BotApiTransport>(telegram)],
  );

  Map<String, String> signed() => {
    'Authorization': 'tma ${telegram.initData()}',
  };

  test('with init data: the endpoint, as the Telegram user', () async {
    await app.mockMvc
        .get('/api/me', headers: signed())
        .andExpect(status: 200, json: {'id': TelegramTester.defaultUser.id});
  });

  test('a POST with init data needs no CSRF token', () async {
    await app.mockMvc
        .post('/api/me', headers: signed())
        .andExpect(status: 200, json: {'id': TelegramTester.defaultUser.id});
  });

  test('without init data, or with forged ones: 401', () async {
    await app.mockMvc.get('/api/me').andExpect(status: 401);
    await app.mockMvc
        .get(
          '/api/me',
          headers: {'Authorization': 'tma query_id=1&auth_date=1&hash=00'},
        )
        .andExpect(status: 401);
    await app.mockMvc
        .post('/api/me', headers: {'Authorization': 'tma query_id=1'})
        .andExpect(status: 401);
  });

  test(
    "the site's pages keep their login: init data do not open them",
    () async {
      final page = await app.mockMvc.get('/admin', headers: signed());
      expect(page.response.statusCode, isNot(200));
      await app.mockMvc
          .get(
            '/admin',
            headers: {'Authorization': 'Basic dXNlcjp3cm9uZw=='},
          )
          .andExpect(status: 401);
    },
  );
}
