// The webhook: the checks of a call (the network, the secret, the body),
// 200 once handled, the last call of an answer in the response, setWebhook
// at the start, and its module in a context.
import 'dart:typed_data';

import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

const _secret = 'webhook_secret-1';
const _token = '123456:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw';

final class _Bot {
  final calls = <String>[];
}

IntrospectedMethod<_Bot> _method(
  String name,
  Object mapping,
  Object? Function(_Bot bot, List<Object?> arguments) invoke, {
  TypeInfo<Object?> returns = const ClassType<String>(),
}) => IntrospectedMethod<_Bot>(
  name,
  invoke: invoke,
  returnTypeInfo: returns,
  annotations: [mapping],
);

void main() {
  final logs = captureLogs();
  late FakeTelegram telegram;
  late _Bot bot;

  WebhookUpdateSource webhook(
    List<IntrospectedMethod<_Bot>> methods, {
    bool replyInResponse = true,
    String? url,
    bool register = true,
    List<String> allowedNetworks = WebhookUpdateSource.defaultNetworks,
    String contextPath = '',
  }) {
    telegram = FakeTelegram();
    bot = _Bot();
    final client = TelegramClient(telegram);
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(
        BeanDefinition<_Bot>(
          name: 'bot',
          create: (_) => bot,
          annotations: const [BotController()],
          annotatedMethods: methods,
        ),
      );
    final handler = TelegramMessageHandler(
      beanFactory: factory,
      client: client,
    )..afterPropertiesSet();
    final source = WebhookUpdateSource(
      client,
      secretToken: _secret,
      contextPath: contextPath,
      url: url,
      register: register,
      allowedNetworks: allowedNetworks,
      replyInResponse: replyInResponse,
      allowedUpdates: () => [for (final k in handler.updateKinds) k.apiName],
    );
    source.start(UpdateDispatcher(handler).dispatch).ignore();
    return source;
  }

  Future<MockServerHttpResponse> post(
    WebhookUpdateSource source,
    Object body, {
    String? secret = _secret,
    String from = '149.154.167.220',
    String path = '/telegram',
  }) async {
    final headers = HttpHeaders()..contentType = 'application/json';
    if (secret != null) {
      headers.set(WebhookUpdateSource.secretHeader, secret);
    }
    final request =
        MockServerHttpRequest(HttpMethod.post, path, headers: headers)
          ..remoteAddress = from
          ..setBody(body);
    final response = MockServerHttpResponse();
    final handler = source.getHandler(request);
    if (handler == null) {
      response.statusCode = 404;
      return response;
    }
    await handler.handle(request, response);
    return response;
  }

  String update(String text) =>
      '{"update_id": 1, "message": {"message_id": 5, "date": 0, '
      '"chat": {"id": 7, "type": "private"}, '
      '"from": {"id": 7, "is_bot": false, "first_name": "Ada"}, '
      '"text": "$text", "entities": [{"type": "bot_command", '
      '"offset": 0, "length": ${text.length}}]}}';

  group('the checks of a call', () {
    late WebhookUpdateSource source;

    setUp(() {
      source = webhook([
        _method('note', const CommandMapping('/note'), (bot, _) {
          bot.calls.add('note');
          return 'Saved';
        }),
      ]);
    });

    test('from elsewhere: 403, before the secret is looked at', () async {
      final response = await post(source, update('/note'), from: '8.8.8.8');
      expect(response.statusCode, 403);
      expect(bot.calls, isEmpty);
    });

    test('an IPv4 address in IPv6 form is checked as IPv4', () async {
      final response = await post(
        source,
        update('/note'),
        from: '::ffff:91.108.4.10',
      );
      expect(response.statusCode, 200);
    });

    test('without the secret, or another one: 401, nothing logged', () async {
      expect(
        (await post(source, update('/note'), secret: null)).statusCode,
        401,
      );
      expect(
        (await post(
          source,
          update('/note'),
          secret: 'webhook_secret-2',
        )).statusCode,
        401,
      );
      expect(bot.calls, isEmpty);
      expect(logs.messages.join(), isNot(contains('webhook_secret-2')));
    });

    test('a body that is no update: 400; a huge one: 413', () async {
      expect((await post(source, 'not json')).statusCode, 400);
      expect((await post(source, '[1, 2]')).statusCode, 400);
      expect((await post(source, Uint8List((1 << 20) + 1))).statusCode, 413);
    });

    test('another path or method: not the webhook', () async {
      expect(
        (await post(source, update('/note'), path: '/other')).statusCode,
        404,
      );
      final get = MockServerHttpRequest(HttpMethod.get, '/telegram');
      expect(source.getHandler(get), isNull);
    });

    test('stopped: 503', () async {
      await source.stop();
      expect((await post(source, update('/note'))).statusCode, 503);
    });

    test('a platform that does not name the caller: 403 and one warning '
        'saying to empty allowed-networks', () async {
      for (final from in ['0.0.0.0', '::', '0.0.0.0']) {
        expect(
          (await post(source, update('/note'), from: from)).statusCode,
          403,
        );
      }
      final warnings = logs.messages
          .where((m) => m.contains('does not name the caller'))
          .toList();
      expect(warnings, hasLength(1));
      expect(warnings.single, contains('allowed-networks: []'));
    });

    test('a caller from another network: 403 without that warning', () async {
      await post(source, update('/note'), from: '8.8.8.8');
      expect(
        logs.messages.where((m) => m.contains('does not name the caller')),
        isEmpty,
      );
    });

    test('allowed-networks empty: any address', () async {
      final open = webhook([
        _method('note', const CommandMapping('/note'), (_, _) => 'Saved'),
      ], allowedNetworks: const []);
      expect(
        (await post(open, update('/note'), from: '8.8.8.8')).statusCode,
        200,
      );
    });
  });

  group('the answer', () {
    test('the last call of the answer goes into the response', () async {
      final source = webhook([
        _method('note', const CommandMapping('/note'), (_, _) => 'Saved'),
      ]);
      final response = await post(source, update('/note'));
      expect(response.statusCode, 200);
      expect(response.headers.contentType, 'application/json');
      expect(response.json, {
        'method': 'sendMessage',
        'chat_id': 7,
        'text': 'Saved',
      });
      expect(telegram.methods, isEmpty);
    });

    test('a list: the calls before the last are made, in order', () async {
      final source = webhook([
        _method(
          'two',
          const CommandMapping('/two'),
          (_, _) => [
            const SendMessage(chatId: 7, text: 'one'),
            const SendMessage(chatId: 7, text: 'two'),
          ],
          returns: const ListType(ClassType<BotApiMethod<Object?>>()),
        ),
      ]);
      final response = await post(source, update('/two'));
      expect(telegram.callsOf('sendMessage').single['text'], 'one');
      expect((response.json! as Map)['text'], 'two');
    });

    test('an upload is made, never put in the response', () async {
      final source = webhook([
        _method(
          'photo',
          const CommandMapping('/photo'),
          (_, _) => SendPhoto(
            chatId: 7,
            photo: InputFile.bytes(Uint8List(3), 'a.png'),
          ),
          returns: const ClassType<SendPhoto>(),
        ),
      ]);
      final response = await post(source, update('/photo'));
      expect(response.bodyText, isEmpty);
      expect(telegram.methods, ['sendPhoto']);
    });

    test('reply-in-response: false makes every call', () async {
      final source = webhook([
        _method('note', const CommandMapping('/note'), (_, _) => 'Saved'),
      ], replyInResponse: false);
      final response = await post(source, update('/note'));
      expect(response.bodyText, isEmpty);
      expect(telegram.methods, ['sendMessage']);
    });

    test('a failed handler: 200, so Telegram does not send it again', () async {
      final source = webhook([
        _method(
          'boom',
          const CommandMapping('/boom'),
          (_, _) => throw StateError('boom'),
        ),
      ]);
      expect((await post(source, update('/boom'))).statusCode, 200);
    });
  });

  group('the start', () {
    test('setWebhook with the secret and the kinds', () async {
      webhook([
        _method('note', const CommandMapping('/note'), (_, _) => 'Saved'),
      ], url: 'https://bot.example.com/telegram');
      await Future<void>.delayed(Duration.zero);
      expect(telegram.callsOf('setWebhook').single, {
        'url': 'https://bot.example.com/telegram',
        'secret_token': _secret,
        'allowed_updates': ['message', 'my_chat_member'],
        'max_connections': 40,
      });
    });

    test('without a url, a warning; register: false, nothing', () async {
      webhook([]);
      await Future<void>.delayed(Duration.zero);
      expect(telegram.methods, isEmpty);
      expect(
        logs.messages,
        contains(startsWith('spring.telegram.bot.webhook.url is not set')),
      );
      webhook([], url: 'https://bot.example.com/telegram', register: false);
      await Future<void>.delayed(Duration.zero);
      expect(telegram.methods, isEmpty);
    });

    test('a url to another path: a warning', () async {
      webhook([], url: 'https://bot.example.com/hook');
      await Future<void>.delayed(Duration.zero);
      expect(logs.messages, contains(startsWith('The webhook url ends in')));
    });

    test('a url that ends in the context path and the path (a function '
        "behind its platform's prefix): no warning", () async {
      webhook(
        [],
        url: 'https://ref.supabase.co/functions/v1/bot/telegram',
        contextPath: '/bot',
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        logs.messages.where((m) => m.startsWith('The webhook url ends in')),
        isEmpty,
      );
      expect(telegram.callsOf('setWebhook'), hasLength(1));
    });

    test('a url without the context path: a warning naming the whole '
        'path', () async {
      webhook(
        [],
        url: 'https://bot.example.com/telegram',
        contextPath: '/bot',
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        logs.messages,
        contains(contains('the bot answers /bot/telegram')),
      );
    });

    test('a bad secret or path is refused', () {
      final client = TelegramClient(FakeTelegram());
      for (final secret in ['', 'with space', 'x' * 257]) {
        expect(
          () => WebhookUpdateSource(client, secretToken: secret),
          throwsArgumentError,
        );
      }
      expect(
        () => WebhookUpdateSource(client, secretToken: 'ok', path: 'telegram'),
        throwsArgumentError,
      );
    });
  });

  group('the module', () {
    Future<Object?> failureOf(
      List<String> properties, {
      bool server = true,
      String contextPath = '',
    }) async {
      Object? failure;
      var runner = const ApplicationContextRunner()
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
          .withAutoConfiguration(springSecurityCoreAutoConfiguration)
          .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
          .withAutoConfiguration(
            springBootStarterTelegramWebhookAutoConfiguration,
          )
          .withPropertyValues([
            'spring.telegram.bot.token=$_token',
            ...properties,
          ]);
      if (server) {
        runner = runner.withBean<HttpHandler>(
          () => FunctionHttpHandler(
            (_, ServerHttpResponse response) => response.send(200, ''),
          ),
        );
      }
      await runner.runAsync((context) async {
        failure = context.startupFailure;
        if (failure == null) {
          final source = context.getBean<WebhookUpdateSource>();
          expect(source.path, '/hook');
          expect(source.contextPath, contextPath);
          expect(context.getBean<HandlerMapping>(), same(source));
        }
      });
      return failure;
    }

    test('the webhook from the properties', () async {
      expect(
        await failureOf([
          'spring.telegram.bot.webhook.secret-token=$_secret',
          'spring.telegram.bot.webhook.path=/hook',
        ]),
        isNull,
      );
    });

    test('server.context-path comes before the path', () async {
      expect(
        await failureOf([
          'spring.telegram.bot.webhook.secret-token=$_secret',
          'spring.telegram.bot.webhook.path=/hook',
          'server.context-path=bot/',
        ], contextPath: '/bot'),
        isNull,
      );
    });

    test('without a secret token, the start stops naming it', () async {
      expect(
        '${await failureOf([])}',
        contains('spring.telegram.bot.webhook.secret-token is not set'),
      );
    });

    test('without the web starter, the start stops naming it', () async {
      expect(
        '${await failureOf([
          'spring.telegram.bot.webhook.secret-token=$_secret',
        ], server: false)}',
        contains('add spring_boot_starter_web'),
      );
    });
  });
}
