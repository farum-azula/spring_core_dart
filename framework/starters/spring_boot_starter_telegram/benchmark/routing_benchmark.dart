// What the bot's routing and dispatch cost: TelegramMessageHandler
// .handleUpdate for a bot of 40 routes (15 commands, 10 presses, 5 texts,
// 5 updates by type, a channel post, a fallback, chats filters on some),
// each handler taking its arguments and answering nothing, so no call of
// the Bot API is measured but the empty answer of a press; and the start
// (the routes compiled). Twice: the routes as annotated methods, and the
// same routes registered as functions in a BotRouter. Not part of the
// tests; run with
//   dart compile exe benchmark/routing_benchmark.dart -o /tmp/tg && /tmp/tg
//
// December 2026, Apple M5, AOT, microseconds per handleUpdate (medians of
// 3 runs alternated with the other build, each the median of 5 rounds of
// 50 000 updates), before the engine took registrations / after,
// annotated methods / after, a BotRouter:
//   the last command (of 15):   2.80 / 1.78 / 1.72
//   a press, a variable:        5.40 / 4.43 / 4.23
//   a reply keyboard text:      3.24 / 2.08 / 2.16
//   a location (by type):       3.14 / 2.13 / 2.39
//   nothing else (fallback):    3.24 / 2.39 / 2.33
//   the start (40 routes):     93.2 / 100.1 / 67.1
// After, a message asks only the routes of its kind of update (an index
// built at the start), an argument or a step that answers at once is not
// awaited, and the beans of the update's scope are made only when one is
// asked for: 18 to 36 % less per update. The start of annotated routes
// costs 7 % more (the index); a BotRouter's routes start sooner (no
// method to describe, one parameter at most). Others ran on the machine
// meanwhile: the alternation keeps the builds comparable, not the values
// absolute.
import 'dart:io';

import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';

const _calls = 50000;
const _runs = 5;

final class _Bot {
  int handled = 0;
}

final class _Silent implements BotApiTransport {
  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) async => const {'ok': true, 'result': true};

  @override
  Future<Never> download(String filePath) => throw UnimplementedError();
}

IntrospectedMethod<_Bot> _route(
  String name,
  Object mapping, [
  List<IntrospectedParameter> parameters = const [],
]) => IntrospectedMethod<_Bot>(
  name,
  invoke: (bot, arguments) {
    bot.handled++;
    return null;
  },
  parameters: parameters,
  isVoid: true,
  annotations: [mapping],
);

const _message = IntrospectedParameter(
  'message',
  type: ClassType<Message>(),
);
const _payload = IntrospectedParameter(
  'text',
  type: ClassType<String>(),
  annotations: [Payload()],
);

List<IntrospectedMethod<_Bot>> _routes() => [
  for (var i = 0; i < 15; i++)
    _route(
      'command$i',
      CommandMapping(
        '/c$i',
        chats: i.isEven ? const [ChatType.private] : const [],
      ),
      const [_payload, _message],
    ),
  for (var i = 0; i < 10; i++)
    _route('press$i', CallbackMapping('p$i:{id}'), const [
      IntrospectedParameter(
        'id',
        type: ClassType<int>(),
        annotations: [DestinationVariable()],
      ),
    ]),
  for (var i = 0; i < 5; i++)
    _route('text$i', TextMapping('Button $i'), const [_message]),
  _route('contact', const UpdateMapping(), const [
    IntrospectedParameter('contact', type: ClassType<Contact>()),
  ]),
  _route('location', const UpdateMapping(), const [
    IntrospectedParameter('location', type: ClassType<Location>()),
  ]),
  _route('photo', const UpdateMapping(), const [
    IntrospectedParameter('photo', type: ListType(ClassType<PhotoSize>())),
  ]),
  _route('answer', const UpdateMapping(), const [
    IntrospectedParameter('answer', type: ClassType<PollAnswer>()),
  ]),
  _route('member', const UpdateMapping(), const [
    IntrospectedParameter('member', type: ClassType<ChatMemberUpdated>()),
  ]),
  _route('post', const ChannelPostMapping()),
  _route('rest', const UpdateMapping(fallback: true), const [
    IntrospectedParameter('update', type: ClassType<Update>()),
  ]),
];

// The same 40 routes, registered as functions.
BotRouter _router(_Bot bot) {
  void handled(BotContext context) => bot.handled++;
  final router = BotRouter();
  for (var i = 0; i < 15; i++) {
    router.command(
      '/c$i',
      handled,
      chats: i.isEven ? const [ChatType.private] : const [],
    );
  }
  for (var i = 0; i < 10; i++) {
    router.callback('notes:p$i:{id}', handled);
  }
  for (var i = 0; i < 5; i++) {
    router.text('Button $i', handled);
  }
  return router
    ..on((Contact value, BotContext context) => handled(context))
    ..on((Location value, BotContext context) => handled(context))
    ..on((List<PhotoSize> value, BotContext context) => handled(context))
    ..on((PollAnswer value, BotContext context) => handled(context))
    ..on((ChatMemberUpdated value, BotContext context) => handled(context))
    ..channelPost(handled)
    ..fallback(handled);
}

TelegramMessageHandler _routed(_Bot bot) => TelegramMessageHandler(
  beanFactory: DefaultListableBeanFactory(),
  client: TelegramClient(_Silent()),
  botUsername: 'bench_bot',
  routers: [_router(bot)],
)..afterPropertiesSet();

TelegramMessageHandler _handler(_Bot bot) {
  final factory = DefaultListableBeanFactory()
    ..registerBeanDefinition(
      BeanDefinition<_Bot>(
        name: 'bot',
        create: (_) => bot,
        annotations: const [BotController(callbackPrefix: 'notes')],
        annotatedMethods: _routes(),
      ),
    );
  return TelegramMessageHandler(
    beanFactory: factory,
    client: TelegramClient(_Silent()),
    botUsername: 'bench_bot',
  )..afterPropertiesSet();
}

const Map<String, Object?> _chat = {'id': 7, 'type': 'private'};
const Map<String, Object?> _from = {
  'id': 7,
  'is_bot': false,
  'first_name': 'Ada',
};

Update _text(String text, {bool command = false}) => Update.fromJson({
  'update_id': 1,
  'message': {
    'message_id': 1,
    'date': 0,
    'chat': _chat,
    'from': _from,
    'text': text,
    if (command)
      'entities': [
        {'type': 'bot_command', 'offset': 0, 'length': text.indexOf(' ')},
      ],
  },
});

Future<void> main(List<String> args) async {
  await _measure('annotated methods', _handler);
  if (!args.contains('--annotated-only')) {
    await _measure('a BotRouter', _routed);
  }
}

Future<void> _measure(
  String title,
  TelegramMessageHandler Function(_Bot bot) make,
) async {
  final bot = _Bot();
  final handler = make(bot);
  final cases = <String, Update>{
    'the last command (of 15)': _text('/c14 milk', command: true),
    'a press, a variable': Update.fromJson({
      'update_id': 2,
      'callback_query': {
        'id': 'q',
        'from': _from,
        'chat_instance': '1',
        'data': 'notes:p9:42',
      },
    }),
    'a reply keyboard text': _text('Button 4'),
    'a location (by type)': Update.fromJson({
      'update_id': 3,
      'message': {
        'message_id': 3,
        'date': 0,
        'chat': _chat,
        'from': _from,
        'location': {'latitude': 1.0, 'longitude': 2.0},
      },
    }),
    'nothing else (fallback)': _text('anything'),
  };
  stdout.writeln(
    '$title: microseconds per handleUpdate '
    '(medians of $_runs runs of $_calls):',
  );
  for (final MapEntry(key: name, value: update) in cases.entries) {
    final time = await _median(() => handler.handleUpdate(update));
    stdout.writeln('  ${name.padRight(28)} $time');
  }
  final start = await _median(() async => make(_Bot()), calls: 500);
  stdout.writeln('  ${'the start (40 routes)'.padRight(28)} $start');
  if (bot.handled == 0) throw StateError('nothing was handled');
}

Future<String> _median(
  Future<Object?> Function() call, {
  int calls = _calls,
}) async {
  for (var i = 0; i < calls ~/ 10; i++) {
    await call();
  }
  final times = <double>[];
  for (var run = 0; run < _runs; run++) {
    final watch = Stopwatch()..start();
    for (var i = 0; i < calls; i++) {
      await call();
    }
    times.add(watch.elapsedMicroseconds / calls);
  }
  times.sort();
  return times[_runs ~/ 2].toStringAsFixed(3);
}
