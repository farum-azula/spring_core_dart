// The dispatcher (one chat in order, chats in parallel, a bound, failures
// logged, events), long polling (offsets confirmed after a batch, the
// kinds asked for, a 409 that stops it, failures retried), and a bot end
// to end in a context: getMe, deleteWebhook, getUpdates, the answer.
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

const _secret = '123456:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw';

Map<String, Object?> _updateJson(int id, int chat, String text) => {
  'update_id': id,
  'message': {
    'message_id': id,
    'date': 0,
    'chat': {'id': chat, 'type': 'private'},
    'from': {'id': chat, 'is_bot': false, 'first_name': 'Ada'},
    'text': text,
    if (text.startsWith('/'))
      'entities': [
        {'type': 'bot_command', 'offset': 0, 'length': text.length},
      ],
  },
};

Update _update(int id, int chat, [String text = 'hi']) =>
    Update.fromJson(_updateJson(id, chat, text));

final class _Slow {
  final started = <int>[];
  final gates = <int, Completer<void>>{};
}

/// A transport scripted per method; a method without a script answers
/// `ok` (an empty list for getUpdates, else `true`).
final class _Script implements BotApiTransport {
  final answers = <String, List<Object>>{};
  final calls = <(String, Map<String, Object?>)>[];

  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) async {
    calls.add((method, parameters));
    await Future<void>.delayed(Duration.zero);
    final queue = answers[method];
    if (queue == null || queue.isEmpty) {
      return {
        'ok': true,
        'result': method == 'getUpdates' ? <Object?>[] : true,
      };
    }
    final next = queue.removeAt(0);
    if (next is Exception) throw next;
    return next as Map<String, Object?>;
  }

  @override
  Future<Never> download(String filePath) => throw UnimplementedError();
}

void main() {
  final logs = captureLogs();

  group('UpdateDispatcher', () {
    late _Slow slow;

    UpdateDispatcher dispatcher({
      int concurrency = 64,
      List<Object>? events,
    }) {
      slow = _Slow();
      final factory = DefaultListableBeanFactory()
        ..registerBeanDefinition(
          BeanDefinition<_Slow>(
            name: 'slow',
            create: (_) => slow,
            annotations: const [BotController()],
            annotatedMethods: [
              IntrospectedMethod<_Slow>(
                'any',
                invoke: (bean, arguments) async {
                  final update = arguments.single! as Update;
                  bean.started.add(update.updateId);
                  if (update.message?.text == 'boom') {
                    throw StateError('boom');
                  }
                  await (bean.gates[update.updateId] ??= Completer()).future;
                  return null;
                },
                parameters: const [
                  IntrospectedParameter('update', type: ClassType<Update>()),
                ],
                isVoid: true,
                isFuture: true,
                annotations: const [UpdateMapping(fallback: true)],
              ),
            ],
          ),
        );
      final handler = TelegramMessageHandler(
        beanFactory: factory,
        client: TelegramClient(_Script()),
      )..afterPropertiesSet();
      return UpdateDispatcher(
        handler,
        concurrency: concurrency,
        publisher: events == null ? null : _Events(events),
      );
    }

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('one chat in order, chats in parallel', () async {
      final updates = dispatcher();
      final first = updates.dispatch(_update(1, 7));
      final second = updates.dispatch(_update(2, 7));
      final other = updates.dispatch(_update(3, 8));
      await settle();
      expect(slow.started, [1, 3]);
      slow.gates[1]!.complete();
      await first;
      await settle();
      expect(slow.started, [1, 3, 2]);
      slow.gates[2]!.complete();
      slow.gates[3]!.complete();
      await Future.wait<void>([second, other]);
    });

    test('at most concurrency at once', () async {
      final updates = dispatcher(concurrency: 1);
      final first = updates.dispatch(_update(1, 7));
      final second = updates.dispatch(_update(2, 8));
      await settle();
      expect(slow.started, [1]);
      slow.gates[1]!.complete();
      await first;
      await settle();
      expect(slow.started, [1, 2]);
      slow.gates[2]!.complete();
      await second;
      await updates.idle;
    });

    test(
      'a failure is logged without the text, the event published',
      () async {
        final events = <Object>[];
        final updates = dispatcher(events: events);
        await updates.dispatch(_update(9, 7, 'boom'));
        expect(
          logs.messages,
          contains('The update 9 (message, chat 7) failed'),
        );
        expect(logs.messages.join(), isNot(contains('boom')));
        expect(events.single, isA<TelegramUpdateEvent>());
      },
    );
  });

  group('LongPollingUpdateSource', () {
    test('a batch is confirmed by the next call, once handled', () async {
      final script = _Script();
      script.answers['getUpdates'] = [
        {
          'ok': true,
          'result': [_updateJson(10, 7, 'a'), _updateJson(11, 7, 'b')],
        },
      ];
      final delivered = <int>[];
      final source = LongPollingUpdateSource(
        TelegramClient(script),
        timeout: const Duration(seconds: 25),
        allowedUpdates: () => ['message', 'callback_query'],
      );
      await source.start((update) async => delivered.add(update.updateId));
      while (script.calls.where((c) => c.$1 == 'getUpdates').length < 2) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      await source.stop();
      expect(script.calls.first.$1, 'deleteWebhook');
      expect(delivered, [10, 11]);
      final polls = [
        for (final (method, parameters) in script.calls)
          if (method == 'getUpdates') parameters,
      ];
      expect(polls[0], {
        'limit': 100,
        'timeout': 25,
        'allowed_updates': ['message', 'callback_query'],
      });
      expect(polls[1]['offset'], 12);
    });

    test(
      'a 409 stops it; another failure is retried after a pause',
      () async {
        final script = _Script();
        final pauses = <Duration>[];
        script.answers['getUpdates'] = [
          Exception('connection reset'),
          {
            'ok': false,
            'error_code': 409,
            'description': 'Conflict: terminated by other getUpdates request',
          },
        ];
        final source = LongPollingUpdateSource(
          TelegramClient(script),
          wait: (pause) async => pauses.add(pause),
        );
        await source.start((update) async {});
        while (source.failure == null) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
        expect(source.isRunning, isFalse);
        expect(pauses, [const Duration(seconds: 1)]);
        expect(source.failure, isA<TelegramApiException>());
        expect(
          logs.messages,
          contains(startsWith('Long polling stopped: Conflict')),
        );
      },
    );
  });

  test(
    'a bot end to end: getMe, deleteWebhook, getUpdates, the answer',
    () async {
      final http = _Telegram([_updateJson(20, 7, '/note')]);
      final module = BeanModule('notes', [
        BeanDefinition<_Notes>(
          name: 'notes',
          create: (_) => _Notes(),
          annotations: const [BotController()],
          annotatedMethods: [
            IntrospectedMethod<_Notes>(
              'note',
              invoke: (bean, arguments) => 'Saved',
              returnTypeInfo: const ClassType<String>(),
              annotations: const [CommandMapping('/note')],
            ),
          ],
        ),
      ]);
      await const ApplicationContextRunner()
          .withUserConfiguration(module)
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
          .withAutoConfiguration(springSecurityCoreAutoConfiguration)
          .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
          .withAutoConfiguration(
            springBootStarterTelegramPollingAutoConfiguration,
          )
          .withPropertyValues(['spring.telegram.bot.token=$_secret'])
          .withBean<HttpTransport>(() => http)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            // A context runner calls no ApplicationRunner, as Spring's.
            await context.getBean<TelegramBotRunner>().run(
              ApplicationArguments(const []),
            );
            await http.answered.future.timeout(const Duration(seconds: 5));
          });
      expect(http.methods.take(3), ['getMe', 'deleteWebhook', 'getUpdates']);
      expect(http.bodies['sendMessage'], {'chat_id': 7, 'text': 'Saved'});
      expect(logs.messages, contains('The bot @notes_bot receives updates'));
    },
  );
}

final class _Notes {}

final class _Events implements ApplicationEventPublisher {
  _Events(this.events);

  final List<Object> events;

  @override
  void publishEvent<T extends Object>(T event) => events.add(event);
}

/// The Bot API over HTTP: who the bot is, one batch of [updates], then
/// empty polls; a sendMessage completes [answered].
final class _Telegram implements HttpTransport {
  _Telegram(this.updates);

  final List<Map<String, Object?>> updates;
  final methods = <String>[];
  final bodies = <String, Object?>{};
  final answered = Completer<void>();
  var _polled = false;

  @override
  Future<HttpResponse> send(HttpRequest request) async {
    final method = request.url.pathSegments.last;
    methods.add(method);
    final body = request.body;
    if (body != null && body.isNotEmpty) {
      bodies[method] = jsonDecode(utf8.decode(body));
    }
    final Object? result;
    switch (method) {
      case 'getMe':
        result = {
          'id': 123456,
          'is_bot': true,
          'first_name': 'Notes',
          'username': 'notes_bot',
          for (final flag in const [
            'can_join_groups',
            'can_read_all_group_messages',
            'supports_guest_queries',
            'supports_inline_queries',
            'needs_inline_query_location',
            'can_connect_to_business',
            'has_main_web_app',
            'has_topics_enabled',
            'allows_users_to_create_topics',
            'has_topic_sidebar',
            'can_manage_bots',
            'supports_join_request_queries',
          ])
            flag: false,
        };
      case 'getUpdates':
        if (_polled) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          result = <Object?>[];
        } else {
          _polled = true;
          result = updates;
        }
      case 'sendMessage':
        result = {
          'message_id': 1,
          'date': 0,
          'chat': {'id': 7, 'type': 'private'},
        };
        if (!answered.isCompleted) answered.complete();
      default:
        result = true;
    }
    return HttpResponse(
      200,
      headers: HttpHeaders()..contentType = 'application/json',
      body: utf8.encode(jsonEncode({'ok': true, 'result': result})),
      request: request,
    );
  }

  @override
  Future<StreamedHttpResponse> stream(HttpRequest request) =>
      throw UnimplementedError();

  @override
  void close() {}
}
