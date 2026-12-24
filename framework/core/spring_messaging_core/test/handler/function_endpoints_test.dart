import 'dart:async';

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  final logs = captureLogs();
  late List<String> taken;

  setUp(() => taken = []);

  FunctionEndpoint taking(String name) => FunctionEndpoint(
    name,
    (message) => taken.add('$name: ${message.headers.destinationVariables}'),
  );

  MethodMessageHandler handlerOf(
    Map<String?, MessageEndpoint> endpoints, {
    String destinationSeparator = '/',
    GenericMessagingTemplate? messagingTemplate,
    List<MessageHandlerInterceptor> interceptors = const [],
    Object? Function(GenericMessage<Object?> message)? routingKeyOf,
  }) => MethodMessageHandler(
    beanFactory: DefaultListableBeanFactory(),
    registrations: [
      for (final MapEntry(key: destination, value: endpoint)
          in endpoints.entries)
        MessageEndpointRegistration(MessageMapping(destination), endpoint),
    ],
    interceptors: interceptors,
    routingKeyOf: routingKeyOf,
    messagingTemplate: messagingTemplate,
    destinationSeparator: destinationSeparator,
  )..afterPropertiesSet();

  GenericMessage<Object?> messageTo(String destination) =>
      GenericMessage(null, {MessageHeaders.destinationHeader: destination});

  test(
    'a function registered in code is routed as a mapped method is',
    () async {
      final messageHandler = handlerOf({
        'notes/{id}': taking('one note'),
        'notes/all': taking('all notes'),
      });
      await messageHandler.handleMessage(messageTo('notes/12'));
      await messageHandler.handleMessage(messageTo('notes/all'));
      expect(taken, ['one note: {id: 12}', 'all notes: {}']);
    },
  );

  test('the variables of a destination cannot be changed', () async {
    late Map<String, String> variables;
    final messageHandler = handlerOf({
      'notes/{id}': FunctionEndpoint(
        'one note',
        (message) => variables = message.headers.destinationVariables,
      ),
    });
    await messageHandler.handleMessage(messageTo('notes/12'));
    expect(variables, {'id': '12'});
    expect(() => variables['id'] = '13', throwsUnsupportedError);
  });

  test(
    'a mapping without a destination takes what no other route takes',
    () async {
      final messageHandler = handlerOf({
        null: taking('the rest'),
        'notes/all': taking('all notes'),
      });
      await messageHandler.handleMessage(messageTo('notes/all'));
      await messageHandler.handleMessage(messageTo('elsewhere'));
      await messageHandler.handleMessage(GenericMessage('no destination'));
      expect(taken, [
        'all notes: {}',
        'the rest: {}',
        'the rest: {}',
      ]);
    },
  );

  test('segments are split by the separator of the handler', () async {
    final messageHandler = handlerOf(
      {'notes.{id}': taking('one note')},
      destinationSeparator: '.',
    );
    final handled = await messageHandler.handleMessage(messageTo('notes.1.2'));
    expect(handled, isFalse);
    await messageHandler.handleMessage(messageTo('notes.1/2'));
    expect(taken, ['one note: {id: 1/2}']);
  });

  test(
    'a message no route takes is answered in the zone of its sender',
    () async {
      final messageHandler = handlerOf({'notes/all': taking('all notes')});
      final heldMicrotasks = <void Function()>[];
      // A zone that holds its microtasks, as the fake clock of a test does.
      Zone.current
          .fork(
            specification: ZoneSpecification(
              scheduleMicrotask: (
                self,
                parent,
                zone,
                microtask,
              ) => heldMicrotasks.add(microtask),
            ),
          )
          .run(
            () => unawaited(
              messageHandler.handleMessage(messageTo('elsewhere')),
            ),
          );
      final handled = await messageHandler
          .handleMessage(messageTo('elsewhere'))
          .timeout(const Duration(seconds: 1));
      expect(handled, isFalse);
    },
  );

  test('a failure of the routing is that of the future, not of the call', () {
    final messageHandler = handlerOf(
      {'notes/all': taking('all notes')},
      routingKeyOf: (message) => throw StateError('no routing key'),
    );
    final handled = messageHandler.handleMessage(messageTo('notes/all'));
    expect(handled, throwsStateError);
  });

  test('the result of a function is handled as its annotations say', () async {
    final channel = ExecutorSubscribableChannel();
    final messageHandler = handlerOf(
      {
        'notes/count': const FunctionEndpoint(
          'count the notes',
          _count,
          returnType: ClassType<int>(),
          annotations: [
            SendTo(['notes/counted']),
          ],
        ),
        'notes/counted': FunctionEndpoint(
          'hear of the count',
          (message) => taken.add('counted: ${message.payload}'),
        ),
      },
      messagingTemplate: GenericMessagingTemplate.forChannel(channel),
    );
    channel.subscribe(messageHandler);
    await messageHandler.handleMessage(messageTo('notes/count'));
    expect(taken, ['counted: 2']);
  });

  test('a result no converter writes fails the message', () async {
    final channel = ExecutorSubscribableChannel();
    final messageHandler = handlerOf(
      {
        'notes/count': const FunctionEndpoint(
          'count the notes',
          _count,
          returnType: ClassType<int>(),
          annotations: [SendTo()],
        ),
      },
      messagingTemplate: GenericMessagingTemplate.forChannel(
        channel,
        messageConverter: const StringMessageConverter(),
      ),
    );
    await expectLater(
      messageHandler.handleMessage(
        messageTo('notes/count').withHeaders({
          MessageHeaders.replyChannelHeader: channel,
        }),
      ),
      throwsA(
        isA<MessageConversionException>().having(
          (exception) => exception.message,
          'message',
          'No message converter writes the int count the notes returned',
        ),
      ),
    );
  });

  test(
    'a destination variable the route does not have fails the message',
    () async {
      final channel = ExecutorSubscribableChannel();
      final messageHandler = handlerOf(
        {
          'notes/count': const FunctionEndpoint(
            'count the notes',
            _count,
            returnType: ClassType<int>(),
            annotations: [
              SendTo(['notes/{id}/counted']),
            ],
          ),
        },
        messagingTemplate: GenericMessagingTemplate.forChannel(channel),
      );
      await expectLater(
        messageHandler.handleMessage(messageTo('notes/count')),
        throwsA(
          isA<DestinationResolutionException>().having(
            (exception) => exception.message,
            'message',
            startsWith(
              "@SendTo(['notes/{id}/counted']) takes the destination variable "
              '{id}, and the message has none',
            ),
          ),
        ),
      );
    },
  );

  test('whatever stands in braces is a destination variable', () async {
    final channel = ExecutorSubscribableChannel();
    final messageHandler = handlerOf(
      {
        'notes/count': const FunctionEndpoint(
          'count the notes',
          _count,
          returnType: ClassType<int>(),
          annotations: [
            SendTo([r'${app.feed}']),
          ],
        ),
      },
      messagingTemplate: GenericMessagingTemplate.forChannel(channel),
    );
    await expectLater(
      messageHandler.handleMessage(messageTo('notes/count')),
      throwsA(
        isA<DestinationResolutionException>().having(
          (exception) => exception.message,
          'message',
          startsWith(
            r"@SendTo(['${app.feed}']) takes the destination variable "
            '{app.feed}, and the message has none',
          ),
        ),
      ),
    );
  });

  test('an interceptor overrides the steps it needs only', () async {
    final results = <Object?>[];
    final messageHandler = handlerOf(
      {'notes/count': const FunctionEndpoint('count the notes', _count)},
      interceptors: [_Results(results)],
    );
    await messageHandler.handleMessage(messageTo('notes/count'));
    expect(results, [2]);
  });

  test(
    'an interceptor is asked about each endpoint once, at start, and runs '
    'around those it took',
    () async {
      final watch = _Watch('all notes');
      final messageHandler = handlerOf(
        {'notes/{id}': taking('one note'), 'notes/all': taking('all notes')},
        interceptors: [watch],
      );
      await messageHandler.handleMessage(messageTo('notes/all'));
      await messageHandler.handleMessage(messageTo('notes/all'));
      await messageHandler.handleMessage(messageTo('notes/12'));
      expect(watch.asked, ['one note', 'all notes']);
      expect(watch.calls, 2);
    },
  );

  test(
    'an afterCompletion that fails is logged, and the others are completed',
    () async {
      final completed = <String>[];
      final messageHandler = handlerOf(
        {'notes/count': const FunctionEndpoint('count the notes', _count)},
        interceptors: [
          _Completion('outer', completed),
          _Completion(
            'inner',
            completed,
            fails: true,
          ),
        ],
      );
      final handled = await messageHandler.handleMessage(
        messageTo('notes/count'),
      );
      expect(handled, isTrue);
      expect(completed, ['inner', 'outer']);
      expect(logs.messages, [
        'afterCompletion of _Completion failed after count the notes',
      ]);
    },
  );

  test(
    'the failure of an afterCompletion does not replace that of the endpoint',
    () async {
      final messageHandler = handlerOf(
        {
          'notes/count': FunctionEndpoint(
            'count the notes',
            (message) => throw StateError('closed'),
          ),
        },
        interceptors: [
          _Completion(
            'only',
            [],
            fails: true,
          ),
        ],
      );
      await expectLater(
        messageHandler.handleMessage(messageTo('notes/count')),
        throwsStateError,
      );
    },
  );

  test('two mappings without a destination are ambiguous', () {
    expect(
      () => MethodMessageHandler(
        beanFactory: DefaultListableBeanFactory(),
        registrations: [
          MessageEndpointRegistration(const MessageMapping(), taking('one')),
          MessageEndpointRegistration(const MessageMapping(), taking('other')),
        ],
      ).afterPropertiesSet(),
      throwsA(
        isStateError.having(
          (error) => error.message,
          'message',
          'Invalid message handlers:\n'
              '  - Ambiguous mapping: one and other both map '
              '@MessageMapping()',
        ),
      ),
    );
  });

  test('a malformed pattern of a registration stops the start', () {
    expect(
      () => handlerOf({'notes/{id': taking('one note')}),
      throwsA(
        isStateError.having(
          (error) => error.message,
          'message',
          'Invalid message handlers:\n'
              '  - one note: An unclosed { in "notes/{id"',
        ),
      ),
    );
  });
}

int _count(GenericMessage<Object?> message) => 2;

final class _Results(final List<Object?> _results)
    with MessageInterception
    implements MessageHandlerInterceptor {
  @override
  MessageInterception bind(MessageEndpoint endpoint, List<String> problems) =>
      this;

  @override
  void postHandle(GenericMessage<Object?> message, Object? result) =>
      _results.add(result);
}

final class _Completion(
  final String _name,
  final List<String> _completed, {
  final bool fails = false,
}) with MessageInterception implements MessageHandlerInterceptor {
  @override
  MessageInterception bind(MessageEndpoint endpoint, List<String> problems) =>
      this;

  @override
  void afterCompletion(GenericMessage<Object?> message, Object? error) {
    _completed.add(_name);
    if (fails) {
      throw UnsupportedError('$_name cannot complete');
    }
  }
}

final class _Watch(final String _watched)
    with MessageInterception
    implements MessageHandlerInterceptor {
  final asked = <String>[];
  int calls = 0;

  @override
  MessageInterception? bind(MessageEndpoint endpoint, List<String> problems) {
    asked.add(endpoint.description);
    return endpoint.description == _watched ? this : null;
  }

  @override
  bool preHandle(GenericMessage<Object?> message) {
    calls++;
    return true;
  }
}
