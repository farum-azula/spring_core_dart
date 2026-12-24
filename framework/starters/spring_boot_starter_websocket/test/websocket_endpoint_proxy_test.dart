// A `@WebSocketEndpoint` bean that is a proxy of its interfaces only: an
// endpoint method is called on the bean behind it when the proxy advises
// nothing of that method, and refused when it does. The definition and the
// proxy are written by hand, as the generator writes them.
import 'dart:async';

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_websocket/spring_boot_starter_websocket.dart';
import 'package:test/test.dart';

abstract interface class Notes {
  String add(String text);

  void report(Object error);

  void clear();
}

final class NotesEndpoint implements Notes {
  final added = <String>[];
  final errors = <Object>[];

  @override
  String add(String text) {
    added.add(text);
    return 'added $text';
  }

  @override
  void report(Object error) => errors.add(error);

  @override
  void clear() => added.clear();
}

final class NotesProxy with AdvisedWrapper implements Notes {
  NotesProxy(this._target, this.aopInvoker);

  final Notes _target;

  @override
  final ProxyInvoker aopInvoker;

  @override
  Object get aopTarget => _target;

  @override
  String add(String text) => _target.add(text);

  @override
  void report(Object error) => _target.report(error);

  @override
  void clear() => _target.clear();
}

final class Proceeds implements MethodInterceptor {
  @override
  Object? invoke(MethodInvocation invocation) => invocation.proceed();
}

final class NotesProxyProcessor extends BeanPostProcessor {
  NotesProxyProcessor(this.advised);

  final String advised;

  @override
  Object postProcessAfterInitialization(Object bean, String beanName) {
    if (bean is! NotesEndpoint) {
      return bean;
    }
    return NotesProxy(
      bean,
      ProxyInvoker(
        const [
          MethodSignature(
            name: 'add',
            declaringType: 'Notes',
            targetType: 'NotesEndpoint',
          ),
          MethodSignature(
            name: 'report',
            declaringType: 'Notes',
            targetType: 'NotesEndpoint',
          ),
          MethodSignature(
            name: 'clear',
            declaringType: 'Notes',
            targetType: 'NotesEndpoint',
          ),
        ],
        [
          DefaultPointcutAdvisor(
            NameMatchMethodPointcut([advised]),
            Proceeds(),
          ),
        ],
        beanName,
      ),
    );
  }
}

BeanDefinition<NotesEndpoint> _notes(
  NotesEndpoint endpoint, {
  bool onError = false,
}) => BeanDefinition<NotesEndpoint>(
  name: 'notesEndpoint',
  types: const [NotesEndpoint],
  create: (_) => endpoint,
  annotatedMethods: [
    IntrospectedMethod<NotesEndpoint>(
      'add',
      parameterTypes: const [String],
      parameters: [
        const IntrospectedParameter(
          'text',
          type: ClassType<String>(),
          isRequired: true,
        ),
      ],
      invoke: (bean, arguments) => Function.apply(bean.add, arguments),
      annotations: const [OnMessage()],
    ),
    if (onError)
      IntrospectedMethod<NotesEndpoint>(
        'report',
        parameterTypes: const [Object],
        parameters: [
          const IntrospectedParameter(
            'error',
            type: ClassType<Object>(),
            isRequired: true,
          ),
        ],
        isVoid: true,
        invoke: (bean, arguments) => Function.apply(bean.report, arguments),
        annotations: const [OnError()],
      ),
  ],
  annotations: const [WebSocketEndpoint('/ws/notes')],
);

Future<WebSocketSession> _connect(
  BeanDefinition<NotesEndpoint> definition, {
  required String advised,
}) async {
  final factory = DefaultListableBeanFactory()
    ..registerBeanDefinition(definition)
    ..addBeanPostProcessor(NotesProxyProcessor(advised));
  final mapping = WebSocketHandlerMapping(
    beanFactory: factory,
    mapper: ObjectMapper(),
    sessions: WebSocketSessionRegistry(),
  );
  final request = MockServerHttpRequest(HttpMethod.get, '/ws/notes');
  request.headers
    ..set('Upgrade', 'websocket')
    ..set('Connection', 'Upgrade');
  await mapping.getHandler(request)!.handle(request, MockServerHttpResponse());
  expect(factory.getBeanByName('notesEndpoint'), isA<NotesProxy>());
  final client = await request.webSocketClient;
  return client;
}

void main() {
  final logs = captureLogs();

  test(
    'a proxy advising another method: the bean handles the message',
    () async {
      final endpoint = NotesEndpoint();
      final client = await _connect(_notes(endpoint), advised: 'clear');
      final replies = StreamIterator(client.messages);
      client.sendMessage('milk');
      final replied = await replies.moveNext();
      expect(replied, isTrue);
      expect(replies.current, 'added milk');
      expect(endpoint.added, ['milk']);
      await client.close();
    },
  );

  test('a proxy advising the @OnMessage method: the call is refused and the '
      'session closed', () async {
    final endpoint = NotesEndpoint();
    final client = await _connect(_notes(endpoint), advised: 'add');
    final replies = StreamIterator(client.messages);
    client.sendMessage('milk');
    final replied = await replies.moveNext();
    expect(replied, isFalse);
    expect(client.closeStatus?.code, CloseStatus.serverError.code);
    expect(endpoint.added, isEmpty);
    expect(
      logs.records.map((record) => record.error),
      contains(
        isA<AopConfigException>().having(
          (exception) => exception.message,
          'message',
          contains('past its proxy'),
        ),
      ),
    );
  });

  test('@OnError gets the refusal of an advised @OnMessage method and runs on '
      'the bean; the connection stays', () async {
    final endpoint = NotesEndpoint();
    final client = await _connect(
      _notes(endpoint, onError: true),
      advised: 'add',
    );
    client.sendMessage('milk');
    await pumpEventQueue();
    expect(endpoint.errors, [
      isA<AopConfigException>().having(
        (exception) => exception.message,
        'message',
        contains('past its proxy'),
      ),
    ]);
    expect(endpoint.added, isEmpty);
    expect(client.isOpen, isTrue);
    await client.close();
  });
}
