// A chat bot built on the messaging core, the way a bot for a Twitch chat
// is: each line of the chat becomes a message, a `@MessageMapping()`
// method takes each command, and what a method returns is said in the
// chat.
//
// What a protocol adds to the core is all here: the reader that turns
// lines into messages (`ChatBot`), a parameter of its own (`Chatter`,
// filled by `ChatterArgumentResolver`), what a result means
// (`ChatReplies`) and a rule of its own (`@ModeratorsOnly()`, kept by
// `ModeratorsOnlyInterceptor`). The chat is in memory, so the example
// runs as it is; the generator writes the application
// (spring_gen/example.spring.dart, from `dart run build_runner build`).
//
//   dart run example/example.dart

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'spring_gen/example.spring.dart';
import 'spring_gen/log.spring.dart';

/// Who wrote a line of the chat.
class const Chatter(final String name, {final bool isModerator = false});

/// A line of the chat: the room it was written in, by whom, and its text.
class const ChatLine(
  final String room,
  final Chatter chatter,
  final String text,
);

/// The chat as the bot sees it.
abstract interface class ChatConnection() {
  /// Reads the chat: [onLine] is called with each line.
  void listen(Future<void> Function(ChatLine line) onLine);

  /// Says [text] in [room].
  Future<void> say(String room, String text);
}

/// Only a moderator may call the handler; the lines of the others are
/// left unanswered.
class const ModeratorsOnly();

/// The commands of the chat. The destination of a message is the text of
/// its line, and the words are its segments: `!so {streamer}` takes
/// `!so ann`, and `{seconds}` comes as the `int` its parameter is.
@Controller()
class ChatCommands() {
  @MessageMapping('!hello')
  String hello(Chatter chatter) => 'Hello, ${chatter.name}!';

  @MessageMapping('!so {streamer}')
  String shoutOut(@DestinationVariable() String streamer) =>
      'Go and follow $streamer!';

  @ModeratorsOnly()
  @MessageMapping('!timeout {name} {seconds}')
  String timeout(
    @DestinationVariable() String name,
    @DestinationVariable() int seconds,
  ) => '$name is quiet for $seconds seconds';

  /// Every line no other mapping takes: the payload is its text.
  @MessageMapping()
  String? anythingElse(String text) =>
      text.startsWith('!') ? 'No such command: $text' : null;

  @MessageExceptionHandler()
  String malformed(MessageConversionException exception) =>
      'That is not how the command is written';
}

/// Fills a `Chatter` parameter with who wrote the line.
final class const ChatterArgumentResolver() implements MessageArgumentResolver {
  @override
  MessageArgument? bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) => parameter.type.type == Chatter
      ? (message) => message.headers[ChatBot.chatterHeader]
      : null;
}

/// Says what a handler returns in the room its line was written in.
final class const ChatReplies(
  final ChatConnection _connection,
) implements MessageReturnValueHandler {
  @override
  MessageReturnValueAction? bind(
    MessageReturnType returnType,
    List<String> problems,
  ) => returnType.type.type == String ? _say : null;

  Future<void> _say(Object? text, GenericMessage<Object?> message) async {
    if (text != null) {
      await _connection.say('${message.headers[ChatBot.roomHeader]}', '$text');
    }
  }
}

/// Keeps `@ModeratorsOnly()`: stops the line of anybody else before its
/// handler.
final class const ModeratorsOnlyInterceptor()
    with MessageInterception
    implements MessageHandlerInterceptor {
  @override
  MessageInterception? bind(MessageEndpoint endpoint, List<String> problems) =>
      endpoint.annotations.any((annotation) => annotation is ModeratorsOnly)
      ? this
      : null;

  @override
  bool preHandle(GenericMessage<Object?> message) {
    final chatter = message.headers[ChatBot.chatterHeader];
    return chatter is Chatter && chatter.isModerator;
  }
}

/// Reads the chat: each line becomes a message for the handlers, its
/// destination and its payload the text of the line.
@Log()
@Component()
class ChatBot(
  ChatConnection connection,
  final ExecutorSubscribableChannel _chatLines,
) {
  this {
    connection.listen(_onLine);
  }

  /// The header of the room a line was written in.
  static const String roomHeader = 'room';

  /// The header of the `Chatter` who wrote a line.
  static const String chatterHeader = 'chatter';

  Future<void> _onLine(ChatLine line) async {
    try {
      await _chatLines.send(
        GenericMessage(line.text, {
          MessageHeaders.destinationHeader: line.text,
          roomHeader: line.room,
          chatterHeader: line.chatter,
        }),
      );
    } on MessagingException catch (exception) {
      log.warning('The line "${line.text}" failed', error: exception);
    }
  }
}

/// What the chat protocol is made of: the channel of its lines and the
/// handler subscribed to it, which knows the protocol's own parameter,
/// result and rule. The words of a line are the segments of its
/// destination, so the separator is a space.
@Configuration()
class ChatConfiguration() {
  @Bean()
  ExecutorSubscribableChannel chatLines() =>
      ExecutorSubscribableChannel(name: 'chatLines');

  @Bean()
  MethodMessageHandler chatHandler(
    ConfigurableListableBeanFactory beanFactory,
    ExecutorSubscribableChannel chatLines,
    ChatConnection chat,
  ) {
    final chatHandler = MethodMessageHandler(
      beanFactory: beanFactory,
      registrations: const [
        MessageEndpointRegistration(
          MessageMapping('!ping'),
          FunctionEndpoint(
            'ping',
            _pong,
            returnType: ClassType<String>(),
          ),
        ),
      ],
      argumentResolvers: const [ChatterArgumentResolver()],
      returnValueHandlers: [ChatReplies(chat)],
      interceptors: const [ModeratorsOnlyInterceptor()],
      destinationSeparator: ' ',
    );
    chatLines.subscribe(chatHandler);
    return chatHandler;
  }

  // A handler registered in code, as a router of a protocol registers
  // its own: the same mapping, calling a function.
  static String _pong(GenericMessage<Object?> message) => 'pong';
}

/// A chat in memory: [write] is a line somebody wrote, [said] what the
/// bot said. A bot of a real chat has a bean of its own in its place,
/// and nothing else changes.
@Log()
@Component()
final class InMemoryChat() implements ChatConnection {
  /// What the bot said, each as `#room: text`.
  final List<String> said = [];

  Future<void> Function(ChatLine line) _onLine = (line) async {};

  @override
  void listen(Future<void> Function(ChatLine line) onLine) => _onLine = onLine;

  @override
  Future<void> say(String room, String text) async {
    said.add('#$room: $text');
    log.info('#$room <bot> $text');
  }

  /// A line written in the chat; completes when the bot has handled it.
  Future<void> write(ChatLine line) {
    log.info('#${line.room} <${line.chatter.name}> ${line.text}');
    return _onLine(line);
  }
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  final chat = context.getBean<InMemoryChat>();
  const ann = Chatter('ann');
  const bob = Chatter('bob', isModerator: true);
  Future<void> write(Chatter chatter, String text) => chat.write(
    ChatLine(
      'lobby',
      chatter,
      text,
    ),
  );

  await write(ann, 'hi all');
  await write(ann, '!hello');
  await write(ann, '!so bob');
  await write(ann, '!timeout bob 60');
  await write(bob, '!timeout ann 60');
  await write(bob, '!timeout ann soon');
  await write(bob, '!ping');
  await write(ann, '!dance');
  await context.closeAsync();
}
