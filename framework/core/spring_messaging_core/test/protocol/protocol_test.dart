import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import 'chat_command.dart';
import 'chat_command_route_compiler.dart';
import 'chat_controller_advice.dart';
import 'chat_protocol.dart';
import 'chat_replies.dart';
import 'chatter_argument_resolver.dart';
import 'plain_errors.dart';

void main() {
  final runner = const ApplicationContextRunner().withUserConfiguration(
    chatProtocolBeans,
  );
  late ChatCommandRouteCompiler routeCompiler;
  late ChatReplies chatReplies;

  setUp(() {
    routeCompiler = ChatCommandRouteCompiler();
    chatReplies = ChatReplies();
  });

  MethodMessageHandler chatHandlerOf(AssertableApplicationContext context) =>
      MethodMessageHandler(
        beanFactory: context.context.beanFactory,
        routeCompilers: [routeCompiler],
        argumentResolvers: const [ChatterArgumentResolver()],
        returnValueHandlers: [chatReplies],
        routingKeyOf: (message) => message.headers['command'],
        acceptsMapping: (mapping) => mapping is ChatCommand,
        protocolAdviceTypes: const [ChatControllerAdvice],
      )..afterPropertiesSet();

  MethodMessageHandler plainHandlerOf(AssertableApplicationContext context) =>
      MethodMessageHandler(
        beanFactory: context.context.beanFactory,
        acceptsMapping: (mapping) => mapping is! ChatCommand,
      )..afterPropertiesSet();

  GenericMessage<Object?> command(String name) =>
      GenericMessage(null, {'command': name, 'chatter': 'Ann'});

  test('each handler takes the mappings it accepts', () {
    runner.run((context) {
      List<String> routesOf(MethodMessageHandler handler) => [
        for (final mapped in handler.mappedEndpoints) mapped.route.description,
      ];

      expect(routesOf(chatHandlerOf(context)), [
        "@ChatCommand('hello')",
        "@ChatCommand('closed')",
        "@ChatCommand('unsupported')",
        "@ChatCommand('whisper')",
        "@ChatCommand('topic')",
      ]);
      expect(routesOf(plainHandlerOf(context)), [
        "@MessageMapping('chat/log')",
      ]);
    });
  });

  test('its own resolver fills a parameter, its own handler takes the '
      'result', () async {
    await runner.runAsync((context) async {
      final handled = await chatHandlerOf(
        context,
      ).handleMessage(command('hello'));
      expect(handled, isTrue);
      expect(chatReplies.said, ['Hello, Ann!']);
    });
  });

  test('@SendTo() wins over what the protocol does with a result', () async {
    await runner.runAsync((context) async {
      final replies = ExecutorSubscribableChannel();
      final whispered = replies.messages.first;
      await chatHandlerOf(context).handleMessage(
        command('whisper').withHeaders({
          MessageHeaders.replyChannelHeader: replies,
        }),
      );
      final reply = await whispered;
      expect(reply.payload, 'only to you');
      expect(chatReplies.said, isEmpty);
    });
  });

  test('a route is asked only about the messages of its routing key', () async {
    await runner.runAsync((context) async {
      final chatHandler = chatHandlerOf(context);
      await chatHandler.handleMessage(command('hello'));
      expect(routeCompiler.matchCount, 1);
      final handled = await chatHandler.handleMessage(command('unknown'));
      expect(handled, isFalse);
      expect(routeCompiler.matchCount, 1);
    });
  });

  test('without a routing key every route is asked, in order, until one '
      'takes the message', () async {
    await runner.runAsync((context) async {
      final chatHandler = MethodMessageHandler(
        beanFactory: context.context.beanFactory,
        routeCompilers: [routeCompiler],
        argumentResolvers: const [ChatterArgumentResolver()],
        returnValueHandlers: [chatReplies],
        routingKeyOf: (message) => null,
        acceptsMapping: (mapping) => mapping is ChatCommand,
        protocolAdviceTypes: const [ChatControllerAdvice],
      )..afterPropertiesSet();
      await chatHandler.handleMessage(command('unsupported'));
      expect(routeCompiler.matchCount, 3);
      final handled = await chatHandler.handleMessage(command('unknown'));
      expect(handled, isFalse);
      expect(routeCompiler.matchCount, 3 + 5);
    });
  });

  test("its resolvers are asked after the framework's own, and before "
      'the payload', () async {
    await runner.runAsync((context) async {
      final chatHandler = MethodMessageHandler(
        beanFactory: context.context.beanFactory,
        routeCompilers: [routeCompiler],
        argumentResolvers: const [_EveryString()],
        returnValueHandlers: [chatReplies],
        acceptsMapping: (mapping) => mapping is ChatCommand,
      )..afterPropertiesSet();
      await chatHandler.handleMessage(
        GenericMessage('milk', const {'command': 'topic', 'topic': 'tea'}),
      );
      expect(chatReplies.said, ['tea, says the chat']);
    });
  });

  test("the protocol's advice answers for its handler, as its handler "
      'handles results', () async {
    await runner.runAsync((context) async {
      await chatHandlerOf(context).handleMessage(command('closed'));
      expect(chatReplies.said, ['The chat is closed']);
    });
  });

  test('an advice of every handler answers for the protocol too', () async {
    await runner.runAsync((context) async {
      await chatHandlerOf(context).handleMessage(command('unsupported'));
      expect(context.getBean<PlainErrors>().taken, ['no drafts']);
    });
  });
}

final class const _EveryString() implements MessageArgumentResolver {
  @override
  MessageArgument? bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) => parameter.type.type == String ? (message) => 'the chat' : null;
}
