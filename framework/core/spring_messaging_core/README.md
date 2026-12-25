# spring_messaging_core

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

**Documentation:** [farum-azula.org/components/spring-messaging-core](https://farum-azula.org/components/spring-messaging-core)

Spring Messaging for Dart. A message is a payload with headers. A method
of a `@Controller()` bean takes the messages of its `@MessageMapping()`,
as a web controller's method takes the requests of its `@GetMapping()`.
Messages travel on channels, and a template sends to them by name and
waits for replies.

It is also what a messaging protocol is built on: a chat bot, the events
of a socket, a queue. A protocol says what is its own (how its messages
are routed, its parameters, what a result means); the routing, the
conversion, the exception handlers and the checks at start are this
package's. The Telegram starter is built this way, and
[`example/example.dart`](example/example.dart) is a chat bot written the
way one for a Twitch chat is.

Spring (Java): `spring-messaging`.

## Install

```yaml
dependencies:
  spring_boot_dart: ^0.12.6
  spring_messaging_core: ^0.12.6

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.12.6
```

## Quick start

A controller, and what carries messages to it: a channel, the template
that sends to the channel, and the handler that calls the controllers,
subscribed to the channel.

```dart
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'spring_gen/main.spring.dart';

@Controller()
class NotesController() {
  final List<String> _notes = [];

  @MessageMapping('notes/add')
  void add(String text) => _notes.add(text);

  @SendTo()
  @MessageMapping('notes/count')
  int count() => _notes.length;
}

@Configuration()
class MessagingConfiguration() {
  @Bean()
  ExecutorSubscribableChannel notes() =>
      ExecutorSubscribableChannel(name: 'notes');

  @Bean()
  GenericMessagingTemplate messagingTemplate(
    ExecutorSubscribableChannel notes,
  ) => GenericMessagingTemplate.forChannel(notes);

  @Bean()
  MethodMessageHandler messageHandler(
    ConfigurableListableBeanFactory beanFactory,
    ExecutorSubscribableChannel notes,
    GenericMessagingTemplate messagingTemplate,
    Validator validator,
  ) {
    final messageHandler = MethodMessageHandler(
      beanFactory: beanFactory,
      messagingTemplate: messagingTemplate,
      validator: validator,
    );
    notes.subscribe(messageHandler);
    return messageHandler;
  }
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  final template = context.getBean<GenericMessagingTemplate>();

  await template.convertAndSend('notes/add', 'buy milk');
  final count = await template.convertSendAndReceive<int>('notes/count', null);
  print('$count note');

  await context.closeAsync();
}
```

```sh
dart run build_runner build
dart run bin/main.dart
```

It prints `1 note`. The package declares no beans: the application says
which channels it has and what is subscribed to them. The examples below
are controllers of this application.

More: [Overview](https://farum-azula.org/components/spring-messaging-core).

## Handlers

```dart
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

@Introspected()
class const Note({@NotBlank() required final String text});

@Controller()
class BoardController() {
  final Map<int, String> pinned = {};

  @MessageMapping('board/{place}/pin')
  void pin(
    @Valid() Note note,
    @DestinationVariable() int place,
    @Header('author') String? author,
  ) => pinned[place] = '${note.text} by ${author ?? 'somebody'}';

  @MessageMapping('board/*')
  void unknown(GenericMessage<Object?> message) =>
      throw UnsupportedError('${message.headers.destination}');
}
```

```dart
await template.convertAndSend(
  'board/3/pin',
  const Note(text: 'buy milk'),
  headers: {'author': 'ann'},
);
```

In a pattern `{name}` takes a segment, `{name:regex}` what matches the
expression, and `*` at the end the rest; the most specific pattern that
matches a destination takes its message, wherever its handler is
declared: the one with more text of its own and, with as much, a pattern
of one destination before one with an expression, that before one of
plain variables, and one with `*` last. A parameter is a destination
variable, a header (`@Header()`, or all of them: `@Headers()`), the
message itself, or the payload (`@Payload()`, or any parameter without
an annotation), each converted to the parameter's type; text names the
value of an enum. A `@Valid()` payload is checked by the application's
`Validator`, a list or a map of them element by element.

More: [Message handlers](https://farum-azula.org/components/spring-messaging-core/handlers).

## Results: `@SendTo`

```dart
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

@Controller()
class FeedController() {
  final List<String> feed = [];

  @SendTo(['feed/added'])
  @MessageMapping('feed/add')
  String add(String text) => text.trim();

  @MessageMapping('feed/added')
  void onAdded(String text) => feed.add(text);

  @SendTo()
  @MessageMapping('feed/size')
  int size() => feed.length;
}
```

What a handler returns goes to the one who asked, when the message is a
request (`convertSendAndReceive`), else to the destinations of its
`@SendTo`. On the class, `@SendTo` is that of every handler without its
own. A `{name}` in a destination is the destination variable `name` of
the message: `@SendTo(['rooms/{room}/said'])` beside
`@MessageMapping('rooms/{room}/say')`.

More: [Results: @SendTo](https://farum-azula.org/components/spring-messaging-core/send-to).

## Exceptions

```dart
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

@SendTo()
@Controller()
class ImportController() {
  @MessageMapping('import/{count}')
  String import(@DestinationVariable() int count) => count > 100
      ? throw RangeError.value(count, 'count')
      : 'imported $count notes';

  @MessageExceptionHandler()
  String tooMany(RangeError error) => '${error.invalidValue} is too many';
}

@ControllerAdvice()
class MessagingAdvice() {
  @SendTo()
  @MessageExceptionHandler<FormatException>()
  @MessageExceptionHandler<MessageConversionException>()
  String malformed() => 'that is not how it is written';
}
```

An exception goes to the `@MessageExceptionHandler()` method that takes
its type, the one of the nearest type first: of the controller, then of
the `@ControllerAdvice()` beans. The exception is given to the parameter
declared as an `Exception` or an `Error`. What the method returns goes
where a handler's result goes. An exception nothing handles is thrown
where the message was sent.

More: [Exceptions](https://farum-azula.org/components/spring-messaging-core/exceptions).

## Channels, the template and converters

They are plain objects, with or without a container:

```dart
import 'package:spring_messaging_core/spring_messaging_core.dart';

final class const SignedBy(final String _author) with ChannelInterceptor {
  @override
  GenericMessage<Object?> preSend(
    GenericMessage<Object?> message,
    MessageChannel channel,
  ) => message.withHeaders({'author': _author});
}

Future<void> main() async {
  final channel = ExecutorSubscribableChannel(
    name: 'notes',
    interceptors: const [SignedBy('ann')],
  );
  final template = GenericMessagingTemplate.forChannel(channel);

  channel.messages.listen(
    (message) => print('${message.payload} by ${message.headers['author']}'),
  );
  await template.convertAndSend('notes/add', 'buy milk');
}
```

It prints `buy milk by ann`. A channel hands a message to each
subscriber in the call, or through a `TaskExecutor`: a failure there
goes to the error channel of the message, else to the log. Inside one
application a value travels as it is; where messages come as text or
bytes, a `MessageConverter` reads and writes them: `JsonMessageConverter`
(the `ObjectMapper`), `StringMessageConverter`,
`ByteArrayMessageConverter`, or several in a `CompositeMessageConverter`.

More: [Channels, the template and converters](https://farum-azula.org/components/spring-messaging-core/channels).

## Streams

```dart
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

@Controller()
class WordsController() {
  @SendTo()
  @MessageMapping('words/upper')
  Stream<String> upper(@Payload() Stream<String> words) =>
      words.map((word) => word.toUpperCase());
}
```

```dart
final upper = template.convertSendAndReceiveStream<String>(
  'words/upper',
  Stream.fromIterable(const ['buy', 'milk']),
);
```

A `Stream` parameter takes a stream payload element by element, and a
`Stream` result is sent on element by element; cancelling the replies
stops the handler's stream at its next element.

More: [Streams](https://farum-azula.org/components/spring-messaging-core/streams).

## Your own protocol

A protocol gives the handler what is its own. Each piece is asked once
for every parameter, result or handler method, at start (`bind`), and
answers with what runs for each message, or with `null`: not mine.
From [`example/example.dart`](example/example.dart), where the lines of
a chat are the messages and the words of a line the segments of its
destination:

```dart
@Controller()
class ChatCommands() {
  @MessageMapping('!hello')
  String hello(Chatter chatter) => 'Hello, ${chatter.name}!';

  @MessageMapping('!so {streamer}')
  String shoutOut(@DestinationVariable() String streamer) =>
      'Go and follow $streamer!';
}
```

```dart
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
```

```dart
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
```

| A protocol's own | Is a |
| --- | --- |
| Parameters (who wrote the line) | `MessageArgumentResolver` |
| What a result means (said in the chat) | `MessageReturnValueHandler` |
| Rules around a call (moderators only, a rate limit) | `MessageHandlerInterceptor` |
| Kinds of mapping (a `@ChatCommand('hello')` of its own) | a class that extends `MessageMapping`, and a `MessageRouteCompiler` |
| Handlers registered in code (a router) | `MessageEndpointRegistration` |
| Advice of its controllers only | `ProtocolAdvice` |

More: [Your own protocol](https://farum-azula.org/components/spring-messaging-core/protocols),
[A chat bot for Twitch](https://farum-azula.org/components/spring-messaging-core/twitch-bot).

## Mistakes stop the build or the start

Nothing about a handler is left to fail with its first message.

- The build (`dart run build_runner build`) refuses, in its one report:
  an annotation where it does nothing (`@SendTo` on a service, or on a
  handler that returns nothing), a malformed pattern, a
  `@DestinationVariable()` or a `{name}` of a `@SendTo` that the pattern
  has not, a `@MessageExceptionHandler()` that names no type, two
  exception handlers of one class for the same type.
- The start refuses, all at once: two handlers of one destination
  (`notes/{id}` and `notes/{note}` are one), two exception handlers of
  one type in a bean, a result nothing takes, a
  `@DestinationVariable()` of a type text does not convert to, `@SendTo`
  destinations without a template, `@Valid()` without a validator, and
  whatever a protocol's own pieces find wrong.

```text
Invalid message handlers:
  - NotesController.count: returns int, which no return value handler takes
  - Ambiguous mapping: NotesController.add and NotesController.put both map @MessageMapping('notes/add')
```

## Testing

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

import 'spring_gen/notes.test.spring.dart';

@SpringBootTest(application: 'bin/main.dart')
class NotesTest() {
  @Autowired()
  late GenericMessagingTemplate messagingTemplate;

  @Test()
  Future<void> aNoteAddedIsCounted() async {
    await messagingTemplate.convertAndSend('notes/add', 'buy milk');
    final count = await messagingTemplate.convertSendAndReceive<int>(
      'notes/count',
      null,
    );
    expect(count, 1);
  }
}

void main() => runSpringTests();
```

The test sends as the application does, and a failure of a handler
fails the send. It needs `spring_boot_starter_test` and `test` among the
`dev_dependencies`.

More: [Testing](https://farum-azula.org/components/spring-messaging-core/testing).

## Differences from Spring

| | Spring | Here | Why |
| --- | --- | --- | --- |
| The message | the `Message` interface and `GenericMessage` | one class, `GenericMessage<T>` | a protocol's own `Message` (a chat's) does not clash with it |
| `id` and `timestamp` headers | made for every message | none | a random id and a clock for every message cost more than its dispatch; a protocol sets the headers it needs |
| Extension points | given the parameter or the result type with every message (`resolveArgument`, `handleReturnValue`) | asked once, at start (`bind`) | nothing is looked up for a message, and a mistake stops the start |
| Exception types | `@MessageExceptionHandler({A.class, B.class})` | `@MessageExceptionHandler<A>()`, repeated | a Dart `Type` cannot be asked whether an error is of it; a type argument can |
| An exception nothing handles | logged | thrown where the message was sent | a failure is never only a line in a log |
| `@Header` | `required`, `defaultValue` | the parameter's own type and default | null safety and default values say it already |
| A request's reply | waited for ever | 30 seconds (`receiveTimeout`) | a lost reply does not hold its request for ever |
| Streams | `Flux`, on the reactive protocols | a Dart `Stream` in and out, and a stream of replies in the template | a `Stream` is part of the language |

All of them: [Differences from Spring](https://farum-azula.org/components/spring-messaging-core/differences).
