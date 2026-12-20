// Channels, converters and the messaging template, in code: a channel's
// subscribers and interceptors, in the call and in an executor; the
// message converters; sends by name, requests and their replies, and
// @SendTo on handlers read from hand-written bean definitions (what the
// generator records); several protocols' handlers over one container.
import 'dart:async';
import 'dart:typed_data';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

final class _Recorder implements MessageHandler {
  _Recorder([this.fail]);

  final Error? fail;
  final received = <Object?>[];

  @override
  void handleMessage(GenericMessage<Object?> message) {
    received.add(message.payload);
    if (fail case final error?) {
      throw error;
    }
  }
}

final class _Tags implements MessageHandler {
  _Tags(this.tags);

  final List<Object?> tags;

  @override
  void handleMessage(GenericMessage<Object?> message) =>
      tags.add(message.headers['tag']);
}

// Replies to a request once [after] completes: after the request stopped
// waiting. [sent] tells whether the reply channel took it.
final class _LateReply implements MessageHandler {
  _LateReply(this.after);

  final Completer<void> after;
  final sent = Completer<bool>();

  @override
  Future<void> handleMessage(GenericMessage<Object?> message) async {
    final reply = message.headers.replyChannelValue;
    if (reply == null) {
      return;
    }
    await after.future;
    final taken = await reply.send(GenericMessage('late'));
    sent.complete(taken);
  }
}

final class _Tagging with ChannelInterceptor {
  _Tagging(this.log, {this.stop = false});

  final List<String> log;
  final bool stop;

  @override
  GenericMessage<Object?>? preSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
  ) {
    log.add('pre ${message.payload}');
    return stop ? null : message.withHeaders({'tag': 'seen'});
  }

  @override
  void postSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
  ) => log.add('post $sent');

  @override
  void afterSendCompletion(
    GenericMessage<Object?> message,
    MessageChannel channel,
    bool sent,
    Object? error,
  ) => log.add('after ${error.runtimeType}');
}

final class _AroundHandlers
    with ChannelInterceptor, ExecutorChannelInterceptor {
  _AroundHandlers(this.log, {this.skip});

  final List<String> log;
  final MessageHandler? skip;

  @override
  GenericMessage<Object?>? beforeHandle(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
  ) {
    log.add('before');
    return identical(handler, skip) ? null : message;
  }

  @override
  void afterMessageHandled(
    GenericMessage<Object?> message,
    MessageChannel channel,
    MessageHandler handler,
    Object? error,
  ) => log.add('handled ${error.runtimeType}');
}

final class _Notes {
  final added = <String>[];
  final seen = <String>[];
}

final class _Elsewhere {}

// Another protocol's kind of mapping.
final class _ChatMapping extends MessageMapping {
  const _ChatMapping(super.destination);
}

final class _ChatCompiler implements MessageRouteCompiler {
  const _ChatCompiler();

  @override
  MessageRoute? compile(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  ) => mapping is _ChatMapping
      ? const DestinationRouteCompiler().compile(
          MessageMapping(mapping.destination),
          endpoint,
          problems,
        )
      : null;
}

IntrospectedMethod<_Notes> _method(
  String name,
  List<Object> annotations, {
  List<IntrospectedParameter> parameters = const [],
  TypeInfo<Object?>? returns,
  Object? Function(_Notes notes, List<Object?> arguments)? invoke,
}) => IntrospectedMethod<_Notes>(
  name,
  invoke: invoke ?? (notes, arguments) => null,
  parameters: parameters,
  returnTypeInfo: returns,
  isVoid: returns == null,
  annotations: annotations,
);

const _text = IntrospectedParameter('text', type: ClassType<String>());

// The controller's handlers: adds a note, sees an added one, counts them,
// fails on demand; with [tell], also tells of a note, annotated so.
List<IntrospectedMethod<_Notes>> _notesMethods({List<Object>? tell}) => [
  _method(
    'add',
    [const MessageMapping('notes/add')],
    parameters: [_text],
    invoke: (notes, arguments) => notes.added.add(arguments.single! as String),
  ),
  if (tell != null)
    _method(
      'tell',
      [const MessageMapping('notes/tell'), ...tell],
      parameters: [_text],
      returns: const ClassType<String>(),
      invoke: (notes, arguments) => 'told ${arguments.single}',
    ),
  _method(
    'onAdded',
    [const MessageMapping('notes/added')],
    parameters: [_text],
    invoke: (notes, arguments) => notes.seen.add(arguments.single! as String),
  ),
  _method(
    'count',
    [const MessageMapping('notes/count'), const SendTo()],
    returns: const ClassType<int>(),
    invoke: (notes, arguments) => notes.added.length,
  ),
  _method(
    'fail',
    [const MessageMapping('notes/fail'), const SendTo()],
    returns: const ClassType<int>(),
    invoke: (notes, arguments) => throw StateError('no notes today'),
  ),
];

// An application in code: the controller's handlers subscribed to the
// channel `notes`, a template routing every destination through it.
final class _App {
  _App({
    List<IntrospectedMethod<_Notes>>? methods,
    List<Object> classAnnotations = const [],
    TaskExecutor? executor,
    bool template = true,
    Duration? receiveTimeout = const Duration(seconds: 5),
    bool throwExceptionOnLateReply = false,
    MessageConverter? messageConverter,
    Validator? validator,
  }) {
    channel = ExecutorSubscribableChannel(name: 'notes', executor: executor);
    factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(
        BeanDefinition<_Notes>(
          name: 'notesController',
          create: (_) => notes,
          annotations: [const Controller(), ...classAnnotations],
          annotatedMethods: methods ?? _notesMethods(),
        ),
      )
      ..registerBeanDefinition(
        BeanDefinition<MessageChannel>(name: 'notes', create: (_) => channel),
      )
      ..registerBeanDefinition(
        BeanDefinition<_Elsewhere>(
          name: 'elsewhere',
          create: (_) => _Elsewhere(),
        ),
      );
    messagingTemplate = GenericMessagingTemplate.toChannel(
      channel,
      receiveTimeout: receiveTimeout,
      throwExceptionOnLateReply: throwExceptionOnLateReply,
    );
    handler = MethodMessageHandler(
      beanFactory: factory,
      messagingTemplate: template ? messagingTemplate : null,
      messageConverter: messageConverter,
      validator: validator,
    );
  }

  final notes = _Notes();
  late final ExecutorSubscribableChannel channel;
  late final DefaultListableBeanFactory factory;
  late final GenericMessagingTemplate messagingTemplate;
  late final MethodMessageHandler handler;

  _App start() {
    handler.afterPropertiesSet();
    channel.subscribe(handler);
    return this;
  }
}

// A text is not blank.
final class _NotBlank implements Validator {
  @override
  bool supports(Object target) => target is String;

  @override
  void validate(Object target, Errors errors) {
    if ((target as String).isEmpty) {
      errors.reject('blank');
    }
  }
}

Matcher _deliveryFailedBy<E>() => isA<MessageDeliveryException>().having(
  (error) => error.cause,
  'cause',
  isA<E>(),
);

void main() {
  group('ExecutorSubscribableChannel', () {
    test('hands a message to each subscriber, in the call', () async {
      final first = _Recorder();
      final second = _Recorder();
      final channel = ExecutorSubscribableChannel()
        ..subscribe(first)
        ..subscribe(second);
      final sent = await channel.send(GenericMessage('hello'));
      expect(sent, isTrue);
      expect(first.received, ['hello']);
      expect(second.received, ['hello']);
    });

    test('a subscriber once; an unsubscribed one gets nothing', () async {
      final recorder = _Recorder();
      final channel = ExecutorSubscribableChannel();
      expect(channel.subscribe(recorder), isTrue);
      expect(channel.subscribe(recorder), isFalse);
      expect(channel.unsubscribe(recorder), isTrue);
      expect(channel.unsubscribe(recorder), isFalse);
      await channel.send(GenericMessage('lost'));
      expect(recorder.received, isEmpty);
    });

    test('an interceptor changes the message, or stops it', () async {
      final log = <String>[];
      final recorder = _Recorder();
      final tags = <Object?>[];
      final channel = ExecutorSubscribableChannel(interceptors: [_Tagging(log)])
        ..subscribe(recorder)
        ..subscribe(_Tags(tags));
      final sent = await channel.send(GenericMessage('a'));
      expect(sent, isTrue);
      expect(tags, ['seen']);
      expect(log, ['pre a', 'post true', 'after Null']);

      log.clear();
      channel.addInterceptor(_Tagging(log, stop: true), index: 0);
      final stopped = await channel.send(GenericMessage('b'));
      expect(stopped, isFalse);
      expect(recorder.received, ['a']);
      expect(log, ['pre b']);
    });

    test("a subscriber's failure is the send's", () async {
      final log = <String>[];
      final channel = ExecutorSubscribableChannel(
        interceptors: [_Tagging(log)],
      )..subscribe(_Recorder(StateError('broken')));
      await expectLater(
        channel.send(GenericMessage('a')),
        throwsA(_deliveryFailedBy<StateError>()),
      );
      expect(log, ['pre a', 'after MessageDeliveryException']);
    });

    test(
      'executor interceptors run around each handler; null skips it',
      () async {
        final log = <String>[];
        final skipped = _Recorder();
        final handled = _Recorder();
        final channel =
            ExecutorSubscribableChannel(
                interceptors: [_AroundHandlers(log, skip: skipped)],
              )
              ..subscribe(skipped)
              ..subscribe(handled);
        await channel.send(GenericMessage('a'));
        expect(skipped.received, isEmpty);
        expect(handled.received, ['a']);
        expect(log, ['before', 'before', 'handled Null']);
      },
    );

    test(
      'with an executor, send returns first; a failure goes to the error '
      'channel',
      () async {
        final executor = SimpleAsyncTaskExecutor();
        final errors = _Recorder();
        final channel = ExecutorSubscribableChannel(executor: executor)
          ..subscribe(_Recorder(StateError('broken')));
        final errorChannel = ExecutorSubscribableChannel()..subscribe(errors);
        final sent = await channel.send(
          GenericMessage('a', {MessageHeaders.errorChannel: errorChannel}),
        );
        expect(sent, isTrue);
        expect(errors.received, isEmpty);
        await executor.whenIdle;
        expect(errors.received.single, _deliveryFailedBy<StateError>());
      },
    );
  });

  group('message converters', () {
    final mapper = ObjectMapper();

    test(
      'JSON: a payload read as the target type, a value written with its '
      'content type',
      () {
        final json = JsonMessageConverter(mapper);
        final message = json.toMessage({'text': 'milk'})!;
        expect(message.payload, '{"text":"milk"}');
        expect(message.headers.contentTypeValue, 'application/json');
        expect(
          json.fromMessage(
            GenericMessage('[1,2]', {
              MessageHeaders.contentType: 'application/json; charset=UTF-8',
            }),
            const ListType<int>(ClassType<int>()),
          ),
          [1, 2],
        );
        final bytes = JsonMessageConverter(
          mapper,
          serializedPayload: SerializedPayload.bytes,
        ).toMessage(7)!;
        expect(bytes.payload, isA<Uint8List>());
        expect(
          json.fromMessage(
            GenericMessage(bytes.payload, {
              MessageHeaders.contentType: 'application/vnd.notes+json',
            }),
            const ClassType<int>(),
          ),
          7,
        );
      },
    );

    test('another content type is not read; strict refuses none', () {
      final json = JsonMessageConverter(mapper);
      expect(
        json.fromMessage(
          GenericMessage('1', {MessageHeaders.contentType: 'text/plain'}),
          const ClassType<int>(),
        ),
        isNull,
      );
      expect(json.fromMessage(GenericMessage('1'), const ClassType<int>()), 1);
      expect(
        JsonMessageConverter(
          mapper,
          strictContentTypeMatch: true,
        ).fromMessage(GenericMessage('1'), const ClassType<int>()),
        isNull,
      );
    });

    test('text and bytes', () {
      const text = StringMessageConverter();
      expect(
        text.fromMessage(
          GenericMessage(Uint8List.fromList([104, 105])),
          const ClassType<String>(),
        ),
        'hi',
      );
      expect(text.toMessage(5), isNull);
      expect(text.toMessage('hi')!.headers.contentTypeValue, 'text/plain');
      const bytes = ByteArrayMessageConverter();
      expect(
        bytes.fromMessage(GenericMessage([1, 2]), const ClassType<Uint8List>()),
        Uint8List.fromList([1, 2]),
      );
    });

    test('the composite asks each in turn; the generic one converts', () {
      final composite = CompositeMessageConverter([
        const StringMessageConverter(),
        GenericMessageConverter(),
      ]);
      expect(
        composite.fromMessage(GenericMessage('42'), const ClassType<int>()),
        42,
      );
      expect(
        composite.fromMessage(GenericMessage('42'), const ClassType<String>()),
        '42',
      );
      expect(composite.toMessage(3)!.payload, 3);
      expect(
        const SimpleMessageConverter().fromMessage(
          GenericMessage('42'),
          const ClassType<int>(),
        ),
        isNull,
      );
    });

    test('a @Payload() argument is read by the converter first', () async {
      final notes = _Notes();
      final factory = DefaultListableBeanFactory()
        ..registerBeanDefinition(
          BeanDefinition<_Notes>(
            name: 'notes',
            create: (_) => notes,
            annotations: const [Controller()],
            annotatedMethods: [
              _method(
                'addAll',
                [const MessageMapping('notes/all')],
                parameters: [
                  const IntrospectedParameter(
                    'texts',
                    type: ListType<String>(ClassType<String>()),
                    annotations: [Payload()],
                  ),
                ],
                invoke: (notes, arguments) =>
                    notes.added.addAll(arguments.single! as List<String>),
              ),
            ],
          ),
        );
      final handler = MethodMessageHandler(
        beanFactory: factory,
        messageConverter: JsonMessageConverter(mapper),
      )..afterPropertiesSet();
      await handler.handleMessage(
        GenericMessage('["milk","bread"]', {
          MessageHeaders.destination: 'notes/all',
        }),
      );
      expect(notes.added, ['milk', 'bread']);
    });
  });

  group('GenericMessagingTemplate', () {
    test(
      'sends by name: the destination routes the message to its handler',
      () async {
        final app = _App().start();
        await app.messagingTemplate.convertAndSend('notes/add', 'milk');
        expect(app.notes.added, ['milk']);
      },
    );

    test('a request gets the reply of a @SendTo() handler', () async {
      final app = _App().start();
      await app.messagingTemplate.convertAndSend('notes/add', 'milk');
      final count = await app.messagingTemplate.convertSendAndReceive<int>(
        'notes/count',
        null,
      );
      expect(count, 1);
    });

    test(
      'null goes as a message without a payload, past the converter',
      () async {
        final received = _Recorder();
        final channel = ExecutorSubscribableChannel()..subscribe(received);
        final template = GenericMessagingTemplate.toChannel(
          channel,
          messageConverter: JsonMessageConverter(ObjectMapper()),
        );
        await template.convertAndSend('notes', null);
        expect(received.received, [null]);
      },
    );

    test("a handler's failure is the request's", () async {
      final app = _App().start();
      await expectLater(
        app.messagingTemplate.sendAndReceive(
          'notes/fail',
          GenericMessage(null),
        ),
        throwsA(_deliveryFailedBy<StateError>()),
      );
    });

    test(
      "in an executor, the handler's failure comes back on the error channel",
      () async {
        final app = _App(executor: SimpleAsyncTaskExecutor()).start();
        await expectLater(
          app.messagingTemplate.sendAndReceive(
            'notes/fail',
            GenericMessage(null),
          ),
          throwsA(_deliveryFailedBy<StateError>()),
        );
      },
    );

    test('no reply in time is null; a late one is dropped', () async {
      final app = _App(
        executor: SimpleAsyncTaskExecutor(),
        receiveTimeout: Duration.zero,
      ).start();
      final after = Completer<void>();
      final late = _LateReply(after);
      app.channel.subscribe(late);
      final reply = await app.messagingTemplate.sendAndReceive(
        'nowhere',
        GenericMessage(null),
      );
      expect(reply, isNull);
      after.complete();
      final taken = await late.sent.future;
      expect(taken, isFalse);
    });

    test('channel beans by name; no bean, or no channel, fails', () async {
      final app = _App();
      final received = _Recorder();
      app.channel.subscribe(received);
      final template = GenericMessagingTemplate(
        destinationResolver: BeanFactoryChannelResolver(app.factory),
      );
      await template.convertAndSend('notes', 'direct');
      expect(received.received, ['direct']);
      await expectLater(
        template.send('missing', GenericMessage(null)),
        throwsA(isA<DestinationResolutionException>()),
      );
      await expectLater(
        template.send('elsewhere', GenericMessage(null)),
        throwsA(isA<DestinationResolutionException>()),
      );
    });
  });

  group('@SendTo', () {
    test("a handler's result goes to its destinations", () async {
      final app = _App(
        methods: _notesMethods(
          tell: [
            const SendTo(['notes/added']),
          ],
        ),
      ).start();
      await app.messagingTemplate.convertAndSend('notes/tell', 'milk');
      expect(app.notes.seen, ['told milk']);
    });

    test("the class's, for a handler without one of its own", () async {
      final app = _App(
        methods: _notesMethods(tell: const []),
        classAnnotations: [
          const SendTo(['notes/added']),
        ],
      ).start();
      await app.messagingTemplate.convertAndSend('notes/add', 'milk');
      await app.messagingTemplate.convertAndSend('notes/tell', 'bread');
      expect(app.notes.seen, ['told bread']);
      final count = await app.messagingTemplate.convertSendAndReceive<int>(
        'notes/count',
        null,
      );
      expect(count, 1);
      expect(app.notes.seen, ['told bread']);
    });

    test('destinations without a template stop the start', () {
      final app = _App(
        methods: _notesMethods(
          tell: [
            const SendTo(['notes/added']),
          ],
        ),
        template: false,
      );
      expect(
        app.handler.afterPropertiesSet,
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains(
              '_Notes.tell: @SendTo([notes/added]) sends through a messaging '
              'template, and its MethodMessageHandler has none',
            ),
          ),
        ),
      );
    });

    test('@SendTo() without a reply channel fails the message', () async {
      final app = _App().start();
      await expectLater(
        app.channel.send(
          GenericMessage(null, {MessageHeaders.destination: 'notes/count'}),
        ),
        throwsA(isA<DestinationResolutionException>()),
      );
    });
  });

  group('streams', () {
    const strings = GenericType<Stream<String>>([ClassType<String>()]);

    Future<void> keep(_Notes notes, Object? argument) async {
      switch (argument) {
        case final Stream<Object?> stream:
          await for (final note in stream) {
            notes.added.add('$note');
          }
        case final List<Object?> list:
          notes.added.addAll([for (final note in list) '$note']);
      }
    }

    // A handler answering by hand: sends [replies] to the request's reply
    // channel, noting whether each was taken.
    Future<void> answer(
      _Notes notes,
      Object? request,
      List<GenericMessage<Object?>> replies,
    ) async {
      final message = request! as GenericMessage<Object?>;
      final reply = message.headers.replyChannelValue!;
      for (final each in replies) {
        final taken = await reply.send(each);
        notes.seen.add('${each.payload}: $taken');
      }
    }

    GenericMessage<Object?> end() =>
        GenericMessage(null, {MessageHeaders.replyComplete: true});

    Stream<String> failing() async* {
      yield 'milk';
      throw StateError('no bread');
    }

    // `notes/list` answers with [elements] of its stream; `notes/import`
    // takes a stream of [parameter]'s type, keeping each note; [extra]
    // handlers beside them.
    _App streaming(
      Stream<String> Function() elements, {
      List<String> sendTo = const [],
      TaskExecutor? executor,
      Duration? receiveTimeout = const Duration(seconds: 5),
      bool throwExceptionOnLateReply = false,
      TypeInfo<Object?> parameter = strings,
      List<Object> parameterAnnotations = const [],
      MessageConverter? messageConverter,
      Validator? validator,
      List<IntrospectedMethod<_Notes>> extra = const [],
    }) => _App(
      methods: [
        ..._notesMethods(),
        ...extra,
        _method(
          'list',
          [const MessageMapping('notes/list'), SendTo(sendTo)],
          returns: strings,
          invoke: (notes, arguments) => elements(),
        ),
        _method(
          'nothing',
          [const MessageMapping('notes/nothing'), const SendTo()],
          returns: const ClassType<String>(nullable: true),
        ),
        _method(
          'import',
          [const MessageMapping('notes/import')],
          parameters: [
            IntrospectedParameter(
              'notes',
              type: parameter,
              annotations: parameterAnnotations,
            ),
          ],
          invoke: (notes, arguments) => keep(notes, arguments.single),
        ),
      ],
      executor: executor,
      receiveTimeout: receiveTimeout,
      throwExceptionOnLateReply: throwExceptionOnLateReply,
      messageConverter: messageConverter,
      validator: validator,
    ).start();

    test(
      "an async* handler's elements go to its destinations one by one, "
      'as they come',
      () async {
        final gate = Completer<void>();
        final app = streaming(
          () async* {
            yield 'milk';
            await gate.future;
            yield 'bread';
          },
          sendTo: ['notes/added'],
        );
        final sent = app.messagingTemplate.convertAndSend('notes/list', null);
        await pumpEventQueue();
        expect(app.notes.seen, ['milk']);
        gate.complete();
        await sent;
        expect(app.notes.seen, ['milk', 'bread']);
      },
    );

    test('a request for one reply gets all the elements as a List', () async {
      final app = streaming(() => Stream.fromIterable(['milk', 'bread']));
      final notes = await app.messagingTemplate
          .convertSendAndReceive<List<String>>('notes/list', null);
      expect(notes, ['milk', 'bread']);
    });

    test(
      'a stream request gets each element as it comes, and ends with the '
      "handler's stream",
      () async {
        final gate = Completer<void>();
        final app = streaming(() async* {
          yield 'milk';
          await gate.future;
          yield 'bread';
        });
        final received = <String>[];
        final done = Completer<void>();
        app.messagingTemplate
            .convertSendAndReceiveStream<String>('notes/list', null)
            .listen(received.add, onDone: done.complete);
        await pumpEventQueue();
        expect(received, ['milk']);
        gate.complete();
        await done.future;
        expect(received, ['milk', 'bread']);
      },
    );

    test(
      'to a stream request, a single value is a stream of one; null, of none',
      () async {
        final app = streaming(Stream.empty);
        await app.messagingTemplate.convertAndSend('notes/add', 'milk');
        final counts = await app.messagingTemplate
            .convertSendAndReceiveStream<int>('notes/count', null)
            .toList();
        expect(counts, [1]);
        final nothing = await app.messagingTemplate
            .convertSendAndReceiveStream<String>('notes/nothing', null)
            .toList();
        expect(nothing, isEmpty);
      },
    );

    test("the handler's failure is the stream's error", () async {
      final app = streaming(() async* {
        yield 'milk';
        throw StateError('no bread today');
      });
      final events = <Object>[];
      final done = Completer<void>();
      app.messagingTemplate
          .convertSendAndReceiveStream<String>('notes/list', null)
          .listen(events.add, onError: events.add, onDone: done.complete);
      await done.future;
      expect(events, ['milk', _deliveryFailedBy<StateError>()]);
    });

    test(
      "in an executor, the handler's failure comes on the error channel",
      () async {
        final app = streaming(
          Stream.empty,
          executor: SimpleAsyncTaskExecutor(),
        );
        await expectLater(
          app.messagingTemplate.convertSendAndReceiveStream<int>(
            'notes/fail',
            null,
          ),
          emitsError(_deliveryFailedBy<StateError>()),
        );
      },
    );

    test("cancelling the replies stops the handler's stream", () async {
      final stopped = Completer<int>();
      final app = streaming(() async* {
        var sent = 0;
        try {
          while (true) {
            yield 'note ${sent++}';
          }
        } finally {
          stopped.complete(sent);
        }
      });
      final first = await app.messagingTemplate
          .convertSendAndReceiveStream<String>('notes/list', null)
          .take(2)
          .toList();
      expect(first, ['note 0', 'note 1']);
      final sent = await stopped.future;
      expect(sent, lessThan(10));
    });

    test(
      'no element in time ends the replies quietly; the late one stops the '
      'handler',
      () async {
        final gate = Completer<void>();
        final stopped = Completer<void>();
        final app = streaming(
          () async* {
            try {
              yield 'milk';
              await gate.future;
              yield 'bread';
              yield 'tea';
            } finally {
              stopped.complete();
            }
          },
          receiveTimeout: const Duration(milliseconds: 50),
        );
        final notes = await app.messagingTemplate
            .convertSendAndReceiveStream<String>('notes/list', null)
            .toList();
        expect(notes, ['milk']);
        gate.complete();
        await stopped.future;
      },
    );

    test(
      'a channel as a stream: each listener gets every message; cancelling '
      'unsubscribes it',
      () async {
        final channel = ExecutorSubscribableChannel(name: 'notes');
        final first = <Object?>[];
        final second = <Object?>[];
        final one = channel.messages.listen((m) => first.add(m.payload));
        final two = channel.messages.listen((m) => second.add(m.payload));
        expect(channel.subscribers, hasLength(2));
        await channel.send(GenericMessage('milk'));
        await channel.send(GenericMessage('bread'));
        await pumpEventQueue();
        expect(first, ['milk', 'bread']);
        expect(second, ['milk', 'bread']);
        await one.cancel();
        expect(channel.subscribers, hasLength(1));
        await channel.send(GenericMessage('tea'));
        await pumpEventQueue();
        expect(first, ['milk', 'bread']);
        expect(second, ['milk', 'bread', 'tea']);
        await two.cancel();
        expect(channel.subscribers, isEmpty);
      },
    );

    test(
      '@Payload() Stream<T> takes a stream element by element, each '
      'converted',
      () async {
        final app = streaming(Stream.empty);
        await app.messagingTemplate.convertAndSend(
          'notes/import',
          Stream.fromIterable([1, 2]),
        );
        expect(app.notes.added, ['1', '2']);
        await app.messagingTemplate.convertAndSend('notes/import', 'milk');
        expect(app.notes.added, ['1', '2', 'milk']);
      },
    );

    test("an element that does not convert is the stream's error", () async {
      final app = streaming(
        Stream.empty,
        parameter: const GenericType<Stream<int>>([ClassType<int>()]),
      );
      await expectLater(
        app.messagingTemplate.convertAndSend(
          'notes/import',
          Stream.fromIterable(['milk']),
        ),
        throwsA(
          isA<MessageConversionException>().having(
            (error) => error.message,
            'message',
            'Cannot convert the element of the payload to int for parameter '
                'notes',
          ),
        ),
      );
    });

    test(
      'a List<T> parameter of a stream waits for all its elements',
      () async {
        final app = streaming(
          Stream.empty,
          parameter: const ListType<String>(ClassType<String>()),
        );
        await app.messagingTemplate.convertAndSend(
          'notes/import',
          Stream.fromIterable(['milk', 'bread']),
        );
        expect(app.notes.added, ['milk', 'bread']);
        await app.messagingTemplate.convertAndSend(
          'notes/import',
          Stream.fromIterable([1, 2]),
        );
        expect(app.notes.added, ['milk', 'bread', '1', '2']);
      },
    );

    test(
      "an exception handler takes a stream's error; its answer goes where "
      'the elements went',
      () async {
        final app = streaming(
          failing,
          sendTo: ['notes/added'],
          extra: [
            _method(
              'sorry',
              [
                const MessageExceptionHandler(),
                const SendTo(['notes/added']),
              ],
              parameters: const [
                IntrospectedParameter('error', type: ClassType<StateError>()),
              ],
              returns: const ClassType<String>(),
              invoke: (notes, arguments) =>
                  'sorry: ${(arguments.single! as StateError).message}',
            ),
          ],
        );
        await app.messagingTemplate.convertAndSend('notes/list', null);
        expect(app.notes.seen, ['milk', 'sorry: no bread']);
        final replies = await app.messagingTemplate
            .convertSendAndReceiveStream<String>('notes/list', null)
            .toList();
        expect(replies, ['milk', 'sorry: no bread']);
      },
    );

    test("a stream's error fails a request for one reply", () async {
      final app = streaming(failing);
      await expectLater(
        app.messagingTemplate.convertSendAndReceive<List<String>>(
          'notes/list',
          null,
        ),
        throwsA(_deliveryFailedBy<StateError>()),
      );
    });

    test(
      'a MessagingException comes back as it is, in the call and from an '
      'executor',
      () async {
        for (final executor in [null, SimpleAsyncTaskExecutor()]) {
          final app = streaming(() async* {
            yield 'milk';
            throw MessageConversionException('no bread');
          }, executor: executor);
          await expectLater(
            app.messagingTemplate.convertSendAndReceiveStream<String>(
              'notes/list',
              null,
            ),
            emitsInOrder([
              'milk',
              emitsError(
                isA<MessageConversionException>().having(
                  (error) => error.message,
                  'message',
                  'no bread',
                ),
              ),
            ]),
          );
        }
      },
    );

    test('in an executor, a stream request gets each element', () async {
      final app = streaming(
        () => Stream.fromIterable(['milk', 'bread']),
        executor: SimpleAsyncTaskExecutor(),
      );
      final notes = await app.messagingTemplate
          .convertSendAndReceiveStream<String>('notes/list', null)
          .toList();
      expect(notes, ['milk', 'bread']);
    });

    test('the request is sent when the stream is listened to', () async {
      var asked = 0;
      final app = streaming(() {
        asked++;
        return Stream.value('milk');
      });
      final replies = app.messagingTemplate.sendAndReceiveStream(
        'notes/list',
        GenericMessage(null),
      );
      await pumpEventQueue();
      expect(asked, 0);
      final payloads = await replies.map((reply) => reply.payload).toList();
      expect(payloads, ['milk']);
      expect(asked, 1);
    });

    test("a reply that does not convert is the stream's error", () async {
      final app = streaming(() => Stream.value('milk'));
      await expectLater(
        app.messagingTemplate.convertSendAndReceiveStream<int>(
          'notes/list',
          null,
        ),
        emitsError(
          isA<MessageConversionException>().having(
            (error) => error.message,
            'message',
            'Cannot convert the reply from notes/list, a String, to int',
          ),
        ),
      );
    });

    test(
      'replies without a payload are skipped; one after the end is late, '
      'and not taken',
      () async {
        final replies = [
          GenericMessage<Object?>('milk'),
          GenericMessage<Object?>(null),
          GenericMessage<Object?>('tea'),
          end(),
          GenericMessage<Object?>('bread'),
        ];
        final app = streaming(
          Stream.empty,
          extra: [
            _method(
              'reply',
              [const MessageMapping('notes/reply')],
              parameters: const [
                IntrospectedParameter(
                  'message',
                  type: ClassType<GenericMessage<Object?>>(),
                ),
              ],
              invoke: (notes, arguments) =>
                  answer(notes, arguments.single, replies),
            ),
          ],
        );
        final notes = await app.messagingTemplate
            .convertSendAndReceiveStream<String>('notes/reply', null)
            .toList();
        expect(notes, ['milk', 'tea']);
        await pumpEventQueue();
        expect(app.notes.seen, [
          'milk: true',
          'null: true',
          'tea: true',
          'null: true',
          'bread: false',
        ]);
      },
    );

    test(
      'with throwExceptionOnLateReply, the late element fails the handler',
      () async {
        final gate = Completer<void>();
        final failed = Completer<Object?>();
        final app = streaming(
          () async* {
            yield 'milk';
            await gate.future;
            yield 'bread';
          },
          receiveTimeout: const Duration(milliseconds: 50),
          throwExceptionOnLateReply: true,
          extra: [
            _method(
              'late',
              [const MessageExceptionHandler()],
              parameters: const [
                IntrospectedParameter(
                  'error',
                  type: ClassType<MessageDeliveryException>(),
                ),
              ],
              invoke: (notes, arguments) => failed.complete(arguments.single),
            ),
          ],
        );
        final notes = await app.messagingTemplate
            .convertSendAndReceiveStream<String>('notes/list', null)
            .toList();
        expect(notes, ['milk']);
        gate.complete();
        final error = await failed.future;
        expect(
          error,
          isA<MessageDeliveryException>().having(
            (error) => error.message,
            'message',
            'A reply from notes/list came after its stream ended',
          ),
        );
      },
    );

    test(
      'receiveTimeout: null waits for each element as long as it takes',
      () async {
        final app = streaming(() async* {
          yield 'milk';
          await Future<void>.delayed(const Duration(milliseconds: 100));
          yield 'bread';
        }, receiveTimeout: null);
        final notes = await app.messagingTemplate
            .convertSendAndReceiveStream<String>('notes/list', null)
            .toList();
        expect(notes, ['milk', 'bread']);
      },
    );

    test('a failure after the replies ended is logged, not thrown', () async {
      final logged = <String>[];
      final stop = SpringLog.listen((record) => logged.add(record.message));
      addTearDown(stop);
      final gate = Completer<void>();
      final app = streaming(() async* {
        yield 'milk';
        await gate.future;
        throw StateError('no bread');
      });
      final first = await app.messagingTemplate
          .convertSendAndReceiveStream<String>('notes/list', null)
          .first;
      expect(first, 'milk');
      gate.complete();
      await pumpEventQueue();
      expect(
        logged,
        contains('The request to notes/list failed after its replies ended'),
      );
    });

    test(
      'a null element sends nothing; a message element goes as it is',
      () async {
        final app = streaming(
          Stream.empty,
          extra: [
            _method(
              'mixed',
              [
                const MessageMapping('notes/mixed'),
                const SendTo(['notes/added']),
              ],
              returns: const GenericType<Stream<Object?>>([DynamicType()]),
              invoke: (notes, arguments) => Stream<Object?>.fromIterable([
                'milk',
                null,
                GenericMessage<Object?>('bread', {'kept': true}),
              ]),
            ),
          ],
        );
        final added = <GenericMessage<Object?>>[];
        final listening = app.channel.messages
            .where(
              (message) => message.headers.destinationValue == 'notes/added',
            )
            .listen(added.add);
        await app.messagingTemplate.convertAndSend('notes/mixed', null);
        await pumpEventQueue();
        await listening.cancel();
        expect(app.notes.seen, ['milk', 'bread']);
        expect(added.map((message) => message.headers['kept']), [null, true]);
        final replies = await app.messagingTemplate
            .convertSendAndReceiveStream<String>('notes/mixed', null)
            .toList();
        expect(replies, ['milk', 'bread']);
      },
    );

    test('@Valid() on a Stream<T> checks each element as it comes', () async {
      final app = streaming(
        Stream.empty,
        parameterAnnotations: const [Payload(), Valid()],
        validator: _NotBlank(),
      );
      await expectLater(
        app.messagingTemplate.convertAndSend(
          'notes/import',
          Stream.fromIterable(['milk', '', 'tea']),
        ),
        throwsA(
          isA<MessageArgumentNotValidException>().having(
            (error) => error.bindingResult.allErrors.single.code,
            'code',
            'blank',
          ),
        ),
      );
      expect(app.notes.added, ['milk']);
    });

    test('elements as JSON are read by the converter as T', () async {
      final app = streaming(
        Stream.empty,
        messageConverter: JsonMessageConverter(ObjectMapper()),
        parameter: const GenericType<Stream<List<String>>>([
          ListType<String>(ClassType<String>()),
        ]),
      );
      await app.messagingTemplate.convertAndSend(
        'notes/import',
        Stream.fromIterable(['["milk","bread"]', '["tea"]']),
      );
      expect(app.notes.added, ['[milk, bread]', '[tea]']);
    });

    test(
      'a Stream<T> parameter without a payload fails the message; a '
      'nullable one is null',
      () async {
        final app = streaming(Stream.empty);
        await expectLater(
          app.messagingTemplate.convertAndSend('notes/import', null),
          throwsA(
            isA<MessageConversionException>().having(
              (error) => error.message,
              'message',
              'No payload for parameter notes',
            ),
          ),
        );
        final optional = streaming(
          Stream.empty,
          parameter: const GenericType<Stream<String>>([
            ClassType<String>(),
          ], nullable: true),
        );
        await optional.messagingTemplate.convertAndSend('notes/import', null);
        expect(optional.notes.added, isEmpty);
      },
    );

    test("a paused listener's messages wait for it", () async {
      final channel = ExecutorSubscribableChannel(name: 'notes');
      final received = <Object?>[];
      final listening = channel.messages.listen(
        (message) => received.add(message.payload),
      )..pause();
      await channel.send(GenericMessage('milk'));
      await channel.send(GenericMessage('bread'));
      await pumpEventQueue();
      expect(received, isEmpty);
      listening.resume();
      await pumpEventQueue();
      expect(received, ['milk', 'bread']);
      await listening.cancel();
    });
  });

  group('several protocols in one container', () {
    test('each handler takes the mappings it accepts', () async {
      final notes = _Notes();
      final factory = DefaultListableBeanFactory()
        ..registerBeanDefinition(
          BeanDefinition<_Notes>(
            name: 'notes',
            create: (_) => notes,
            annotations: const [Controller()],
            annotatedMethods: [
              _method(
                'plain',
                [const MessageMapping('plain')],
                invoke: (notes, _) => notes.added.add('plain'),
              ),
              _method(
                'chat',
                [const _ChatMapping('chat')],
                invoke: (notes, _) => notes.added.add('chat'),
              ),
            ],
          ),
        );
      final mine = MethodMessageHandler(
        beanFactory: factory,
        accepts: (mapping) => mapping.runtimeType == MessageMapping,
      )..afterPropertiesSet();
      final chat = MethodMessageHandler(
        beanFactory: factory,
        routeCompilers: const [_ChatCompiler()],
        accepts: (mapping) => mapping is _ChatMapping,
      )..afterPropertiesSet();
      expect(mine.handlerMethods.map((m) => m.endpoint.description), [
        '_Notes.plain',
      ]);
      expect(chat.handlerMethods.map((m) => m.endpoint.description), [
        '_Notes.chat',
      ]);
      expect(
        () => MethodMessageHandler(beanFactory: factory).afterPropertiesSet(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('no route compiler knows the mapping _ChatMapping'),
          ),
        ),
      );
      final message = GenericMessage<Object?>(null, {
        MessageHeaders.destination: 'chat',
      });
      final byChat = await chat.handleMessage(message);
      final byMine = await mine.handleMessage(message);
      expect(byChat, isTrue);
      expect(byMine, isFalse);
      expect(notes.added, ['chat']);
    });
  });
}
