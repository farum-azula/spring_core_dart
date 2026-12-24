// The hot paths of spring_messaging_core, one benchmark each: a message
// made, a destination matched, a message dispatched to a handler method,
// sent through a channel and through the template.
//
//   dart compile exe benchmark/messaging_benchmark.dart -o /tmp/messaging
//   /tmp/messaging            every benchmark
//   /tmp/messaging handler    those whose name contains "handler"
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'harness.dart';

int sink = 0;

final class Notes() {
  void ping() => sink++;

  void add(String text) => sink += text.length;

  void done(int id) => sink += id;

  void tag(
    String text,
    String user,
    int id,
  ) => sink += id + user.length + text.length;

  String echo(String text) => text;
}

final class const Counted() implements MessageReturnValueHandler {
  @override
  MessageReturnValueAction? bind(
    MessageReturnType returnType,
    List<String> problems,
  ) => returnType.type.type == int
      ? (value, message) => sink += value! as int
      : null;
}

final class const Counting() implements MessageHandler {
  @override
  void handleMessage(GenericMessage<Object?> message) => sink++;
}

final class const PassingSend()
    with ChannelInterceptor, ExecutorChannelInterceptor;

final class const PassingCall()
    with MessageInterception
    implements MessageHandlerInterceptor {
  @override
  MessageInterception bind(MessageEndpoint endpoint, List<String> problems) =>
      this;
}

const _text = IntrospectedParameter(
  'text',
  type: ClassType<String>(),
  isRequired: true,
  annotations: [Payload()],
);

const _user = IntrospectedParameter(
  'user',
  type: ClassType<String>(),
  isRequired: true,
  annotations: [Header('user')],
);

const _id = IntrospectedParameter(
  'id',
  type: ClassType<int>(),
  isRequired: true,
  annotations: [DestinationVariable()],
);

List<IntrospectedMethod<Notes>> _methods(int fillerCount) => [
  IntrospectedMethod<Notes>(
    'ping',
    invoke: (notes, arguments) {
      notes.ping();
      return null;
    },
    isVoid: true,
    annotations: const [MessageMapping('notes/ping')],
  ),
  IntrospectedMethod<Notes>(
    'add',
    parameters: const [_text],
    invoke: (notes, arguments) {
      notes.add(arguments[0]! as String);
      return null;
    },
    isVoid: true,
    annotations: const [MessageMapping('notes/add')],
  ),
  IntrospectedMethod<Notes>(
    'done',
    parameters: const [_id],
    invoke: (notes, arguments) {
      notes.done(arguments[0]! as int);
      return null;
    },
    isVoid: true,
    annotations: const [MessageMapping('notes/{id}/done')],
  ),
  IntrospectedMethod<Notes>(
    'tag',
    parameters: const [
      _text,
      _user,
      _id,
    ],
    invoke: (notes, arguments) {
      notes.tag(
        arguments[0]! as String,
        arguments[1]! as String,
        arguments[2]! as int,
      );
      return null;
    },
    isVoid: true,
    annotations: const [MessageMapping('notes/{id}/tag')],
  ),
  IntrospectedMethod<Notes>(
    'echo',
    parameters: const [_text],
    returnTypeInfo: const ClassType<String>(),
    invoke: (notes, arguments) => notes.echo(arguments[0]! as String),
    annotations: const [MessageMapping('notes/echo'), SendTo()],
  ),
  for (var index = 0; index < fillerCount; index++)
    IntrospectedMethod<Notes>(
      'filler$index',
      invoke: (notes, arguments) {
        notes.ping();
        return null;
      },
      isVoid: true,
      annotations: [MessageMapping('filler/topic-number-$index')],
    ),
];

// A handler of the five methods of [Notes] and [fillerCount] more routes.
MethodMessageHandler _handlerWith(
  int fillerCount, {
  GenericMessagingTemplate? messagingTemplate,
  List<MessageHandlerInterceptor> interceptors = const [],
}) {
  final notes = Notes();
  final beanFactory = DefaultListableBeanFactory()
    ..registerBeanDefinition(
      BeanDefinition<Notes>(
        name: 'notes',
        create: (_) => notes,
        annotations: const [Controller()],
        annotatedMethods: _methods(fillerCount),
      ),
    );
  return MethodMessageHandler(
    beanFactory: beanFactory,
    returnValueHandlers: const [Counted()],
    interceptors: interceptors,
    messagingTemplate: messagingTemplate,
  )..afterPropertiesSet();
}

GenericMessage<Object?> _messageTo(
  String destination, [
  Object? payload,
  Map<String, Object?> headers = const {},
]) => GenericMessage(payload, {
  MessageHeaders.destinationHeader: destination,
  ...headers,
});

void _messages() {
  const threeHeaders = {
    'destination': 'notes/add',
    'user': 'ann',
    'contentType': 'text/plain',
  };
  final message = GenericMessage<Object?>('milk', threeHeaders);
  const oneHeader = {'replyChannel': 1};
  benchmark('message: GenericMessage(payload)', (count) {
    for (var index = 0; index < count; index++) {
      sink += GenericMessage<Object?>('milk').payload == null ? 0 : 1;
    }
  });
  benchmark('message: GenericMessage(payload, 3 headers)', (count) {
    for (var index = 0; index < count; index++) {
      sink += GenericMessage<Object?>('milk', threeHeaders).headers.length;
    }
  });
  benchmark('message: withHeaders(1) on 3 headers', (count) {
    for (var index = 0; index < count; index++) {
      sink += message.withHeaders(oneHeader).headers.length;
    }
  });
  benchmark('message: headers.destination', (count) {
    for (var index = 0; index < count; index++) {
      sink += message.headers.destination!.length;
    }
  });
}

void _patterns() {
  final exact = DestinationPattern.parse('notes/all/recent');
  final variable = DestinationPattern.parse('notes/{id}/done');
  final expression = DestinationPattern.parse(r'notes/{id:\d+}/tags/{tag}');
  benchmark('pattern: exact, hit', (count) {
    for (var index = 0; index < count; index++) {
      sink += exact.match('notes/all/recent')!.length;
    }
  });
  benchmark('pattern: exact, miss in the first segment', (count) {
    for (var index = 0; index < count; index++) {
      sink += exact.match('files/all/recent') == null ? 1 : 0;
    }
  });
  benchmark('pattern: one variable, hit', (count) {
    for (var index = 0; index < count; index++) {
      sink += variable.match('notes/12/done')!.length;
    }
  });
  benchmark('pattern: one variable, miss in the first segment', (count) {
    for (var index = 0; index < count; index++) {
      sink += variable.match('files/12/done') == null ? 1 : 0;
    }
  });
  benchmark('pattern: expression and variable, hit', (count) {
    for (var index = 0; index < count; index++) {
      sink += expression.match('notes/12/tags/home')!.length;
    }
  });
}

void _handlers() {
  for (final fillerCount in [0, 100]) {
    final handler = _handlerWith(fillerCount);
    final messages = {
      'no arguments': _messageTo('notes/ping'),
      '@Payload String': _messageTo('notes/add', 'buy milk'),
      '@DestinationVariable int': _messageTo('notes/12/done'),
      'payload, @Header, variable': _messageTo(
        'notes/12/tag',
        'buy milk',
        const {'user': 'ann'},
      ),
      'no route takes it': _messageTo('nowhere/at/all'),
    };
    for (final MapEntry(key: name, value: message) in messages.entries) {
      benchmark('handler[$fillerCount routes]: $name', (count) async {
        for (var index = 0; index < count; index++) {
          await handler.handleMessage(message);
        }
      });
    }
  }
  final intercepted = _handlerWith(
    0,
    interceptors: const [PassingCall(), PassingCall()],
  );
  final ping = _messageTo('notes/ping');
  benchmark('handler: no arguments, 2 interceptors', (count) async {
    for (var index = 0; index < count; index++) {
      await intercepted.handleMessage(ping);
    }
  });
}

void _channels() {
  final message = GenericMessage<Object?>('milk');
  final bare = ExecutorSubscribableChannel()..subscribe(const Counting());
  final intercepted = ExecutorSubscribableChannel(
    interceptors: const [PassingSend(), PassingSend()],
  )..subscribe(const Counting());
  benchmark('channel: send, 1 subscriber', (count) async {
    for (var index = 0; index < count; index++) {
      await bare.send(message);
    }
  });
  benchmark('channel: send, 1 subscriber, 2 interceptors', (count) async {
    for (var index = 0; index < count; index++) {
      await intercepted.send(message);
    }
  });
}

void _templates() {
  final channel = ExecutorSubscribableChannel();
  final template = GenericMessagingTemplate.forChannel(channel);
  channel.subscribe(_handlerWith(20, messagingTemplate: template));
  final addressed = _messageTo('notes/add', 'buy milk');
  benchmark('template: send (addressed message)', (count) async {
    for (var index = 0; index < count; index++) {
      await template.send('notes/add', addressed);
    }
  });
  benchmark('template: convertAndSend to @Payload String', (count) async {
    for (var index = 0; index < count; index++) {
      await template.convertAndSend('notes/add', 'buy milk');
    }
  });
  benchmark('template: convertAndSend to a variable route', (count) async {
    for (var index = 0; index < count; index++) {
      await template.convertAndSend('notes/12/done', null);
    }
  });
  benchmark('template: convertSendAndReceive (@SendTo reply)', (count) async {
    for (var index = 0; index < count; index++) {
      final reply = await template.convertSendAndReceive<String>(
        'notes/echo',
        'buy milk',
      );
      sink += reply!.length;
    }
  });
}

void _converters() {
  final objectMapper = ObjectMapper();
  final json = JsonMessageConverter(objectMapper);
  const numbers = ListType<int>(ClassType<int>());
  final written = json.toMessage([
    1,
    2,
    3,
  ])!;
  final withCharset = GenericMessage<Object?>('[1,2,3]', const {
    MessageHeaders.contentTypeHeader: 'application/json; charset=UTF-8',
  });
  final composite = CompositeMessageConverter([
    const ByteArrayMessageConverter(),
    const StringMessageConverter(),
    json,
  ]);
  benchmark('converter: ObjectMapper alone, write + read', (count) {
    for (var index = 0; index < count; index++) {
      final text = objectMapper.writeValueAsString(const [
        1,
        2,
        3,
      ]);
      sink += objectMapper.readValue<Object?>(text, numbers) == null ? 0 : 1;
    }
  });
  benchmark('converter: JSON toMessage + fromMessage', (count) {
    for (var index = 0; index < count; index++) {
      final message = json.toMessage(const [
        1,
        2,
        3,
      ])!;
      sink += json.fromMessage(message, numbers) == null ? 0 : 1;
    }
  });
  benchmark('converter: JSON fromMessage, with a charset', (count) {
    for (var index = 0; index < count; index++) {
      sink += json.fromMessage(withCharset, numbers) == null ? 0 : 1;
    }
  });
  benchmark('converter: composite of 3, fromMessage (JSON last)', (count) {
    for (var index = 0; index < count; index++) {
      sink += composite.fromMessage(written, numbers) == null ? 0 : 1;
    }
  });
}

Future<int> _completed() async => 1;

Future<void> main(List<String> arguments) async {
  _messages();
  _patterns();
  _handlers();
  _channels();
  _templates();
  _converters();
  benchmark('baseline: await of one async function', (count) async {
    for (var index = 0; index < count; index++) {
      sink += await _completed();
    }
  });
  await runBenchmarks(arguments);
}
