# spring_messaging_core

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

**Documentation:** [farum-azula.org/components/spring-messaging-core](https://farum-azula.org/components/spring-messaging-core)

Spring Messaging for Dart: the base every messaging protocol of the
framework builds on. A message is a payload with headers; methods of
`@Controller` beans take the messages of their `@MessageMapping`, as a
web controller's methods take the requests of their `@GetMapping`. A
protocol (the Telegram starter's bot updates, a chat's events) brings
its own kinds of mapping, arguments and replies; the routing, the
arguments, the exception handlers and the checks at start are this
package's.

Spring (Java): `spring-messaging`.

## Install

Not on pub.dev yet; take it from the repository:

```yaml
dependencies:
  spring_messaging_core:
    git:
      url: https://github.com/farum-azula/spring_core_dart.git
      path: framework/core/spring_messaging_core
```

The Telegram starter depends on it and re-exports it. It exports
`@ControllerAdvice` (spring_web_dart's) for the advice beans of its
handlers.

## Handlers

```dart
@Controller()
@SendTo(['notes/replies'])
class Notes {
  Notes(this.store);

  final NoteStore store;

  @MessageMapping('notes/{id}/done')
  String done(@DestinationVariable() int id, @Header('user') String user) =>
      store.markDone(id, by: user);

  @MessageMapping('notes')
  void add(@Payload() @Valid() NewNote note) => store.add(note);

  @MessageExceptionHandler()
  String missing(NoteNotFound error) => 'No such note';
}
```

- `{name}` takes a segment, `{name:regex}` one matching the expression,
  `*` at the end the rest; segments are split by `/` unless the protocol
  picks its own separator (a bot's callback data: `:`).
- `@DestinationVariable()` and `@Header()` are converted to the
  parameter's type; `@Payload()` is read by the handler's message
  converter (JSON through the `ObjectMapper`), else converted; a
  `@Valid()` payload is checked first.
- `@MessageExceptionHandler` methods of the controller, then those of the
  `@ControllerAdvice` beans, take a handler's exceptions.
- A result goes on by `@SendTo` (below), here the class's for each of its
  handlers; without one a handler returns nothing, unless its protocol
  takes results (a bot's handler sends them to the chat).

## Replies: `@SendTo`

```dart
@MessageMapping('notes/add')
@SendTo(['notes/added'])
Note add(@Payload() Note note) => store.add(note);

@MessageMapping('notes/{id}')
@SendTo()
Note? find(@DestinationVariable() int id) => store.find(id);
```

- A handler's result goes to the message's reply channel when it has
  one (a request's), else to the `@SendTo` destinations through the
  handler's messaging template; `@SendTo()` answers requests only.
- On a `@Controller` class, `@SendTo` holds for its handlers without
  their own. The build refuses it anywhere else, and the start refuses
  destinations when the handler has no template; a protocol's handler
  (the Telegram bot's) takes the application's `GenericMessagingTemplate`
  bean.

## Channels and the template

```dart
final channel = ExecutorSubscribableChannel(name: 'notes')
  ..subscribe(handler);
final template = GenericMessagingTemplate.toChannel(
  channel,
  messageConverter: JsonMessageConverter(objectMapper),
);

await template.convertAndSend('notes/add', const Note(id: 7, text: 'milk'));
final note = await template.convertSendAndReceive<Note>('notes/7', null);
```

- `ExecutorSubscribableChannel` hands a message to each subscriber, in
  the call, or through a `TaskExecutor` (a failure then goes as an
  `ErrorMessage` to the message's `errorChannel`); `ChannelInterceptor`s
  change or stop messages, `ExecutorChannelInterceptor`s run around each
  handler.
- Converters: `JsonMessageConverter`, `StringMessageConverter`,
  `ByteArrayMessageConverter`, `GenericMessageConverter` (the
  `ConversionService`), `SimpleMessageConverter` and
  `CompositeMessageConverter`; the `contentType` header picks one.
- The template sends by destination name (`BeanFactoryChannelResolver`
  finds channel beans by name, `toChannel` uses one channel); a request
  waits `receiveTimeout` (30 seconds) on a reply channel of its own, and
  a handler's failure comes back as the request's.

[`example/example.dart`](example/example.dart) is a whole application:
a channel, its template and handler as beans, controllers with
`@SendTo`, JSON payloads, streams both ways.

## Streams

```dart
@MessageMapping('notes/import')
@SendTo(['notes/added'])
Stream<Note> addAll(@Payload() Stream<Note> notes) async* {
  await for (final note in notes) {
    yield store.add(note);
  }
}

@MessageMapping('notes/all')
@SendTo()
Stream<Note> all() => Stream.fromIterable(store.all());

await template.convertAndSend('notes/import', Stream.fromIterable(notes));
await for (final note in template.convertSendAndReceiveStream<Note>(
  'notes/all',
  null,
)) {
  print(note.text);
}
final all = await template.convertSendAndReceive<List<Note>>(
  'notes/all',
  null,
  type: const ListType<Note>(ClassType<Note>()),
);
await for (final message in channel.messages) {
  print(message.payload);
}
```

- A handler's `Stream` goes to its `@SendTo` destinations element by
  element as they come; the message is handled when it ends, and its
  error is the handler's (its `@MessageExceptionHandler`s take it).
- `convertSendAndReceiveStream` gets the elements as they come, ends with
  the handler's stream, fails with its failure, and cancelling it stops
  the handler; `convertSendAndReceive` waits for them all, as a `List`.
- `@Payload() Stream<T>` takes a stream payload element by element, each
  converted as it comes (any other payload is a stream of one); a
  `List<T>` waits for all of it. The template sends a `Stream` as it is.
- `channel.messages`: the messages of a `SubscribableChannel` as a
  stream, each listener with a subscription of its own.

More: [Streams](https://farum-azula.org/components/spring-messaging-core/streams).

## The handler of a protocol

`MethodMessageHandler` reads the handlers from the bean definitions when
the container makes it, checks them all (a malformed pattern, two
handlers of one destination, a parameter nothing fills, a result nothing
handles) and stops the start with the whole list; then it gives each
message to the first route that takes it, the more specific first:

```dart
@Configuration()
class Messaging {
  @Bean()
  MethodMessageHandler messageHandler(
    ListableBeanFactory beanFactory,
    GenericMessagingTemplate messagingTemplate,
  ) => MethodMessageHandler(
    beanFactory: beanFactory,
    messagingTemplate: messagingTemplate,
    messageConverter: messagingTemplate.messageConverter,
  );
}

final handled = await handler.handleMessage(
  GenericMessage(null, {MessageHeaders.destination: 'notes/7/done'}),
);
```

A protocol adds what is its own, each found once at start and never per
message:

- its kinds of mapping, which extend `MessageMapping` (as `@GetMapping`
  extends the web's mapping), and a `MessageRouteCompiler` that turns
  them into routes;
- `MessageArgumentResolver`s for its parameters (a bot's `Chat`) and
  `MessageReturnValueHandler`s for its replies (a bot's `String` sent to
  the chat);
- `MessageHandlerInterceptor`s around every call (a bot's security, its
  rate limits);
- `MessageHandlerRegistration`s, the same routes calling functions, for
  the programmatic style (the bot's `BotRouter`);
- `accepts`, the mappings it takes, so that several protocols' handlers
  share one container (the bot's handler takes the bot's mappings and
  the plain `@MessageMapping`s);
- its own kind of `@ControllerAdvice`, which implements `ProtocolAdvice`
  (the bot's `@BotControllerAdvice`), named in `adviceKinds`: only its
  handler reads those beans. A handler reads the exception handlers of
  the controllers it maps and of the advice beans that apply to them, so
  one protocol's answers never stop another's start.

The build checks the handlers too, in the one report of its errors:
where the annotations go, a plain `@MessageMapping`'s pattern and the
`@DestinationVariable`s that are not in it.

## Differences from Spring

- One class, `GenericMessage<T>`, is the message (Spring: the `Message`
  interface and `GenericMessage`), so it does not clash with a protocol's
  own `Message` (Telegram's).
- `@MessageExceptionHandler([...])` matches the listed types exactly; a
  handler's exception parameter matches its subtypes (Dart cannot test
  whether one `Type` is a subtype of another at run time).
- The template's destinations are names; a channel at hand is sent to
  directly. A request waits 30 seconds by default (Spring: as long as it
  takes); `receiveTimeout: null` waits so.
- `@SendTo()` without destinations needs a reply channel (Spring falls
  back to a default destination of the protocol).
- Converters write text by default (`SerializedPayload.string`; Spring
  writes bytes), and a `null` payload is sent as is (Spring's messages
  need one).
- Streams are Dart `Stream`s, in process: a handler's `async*` result and
  a `Stream<T>` parameter (Spring: a `Flux` on its reactive protocols).
  A stream request asks for its replies one by one with the
  `replyStream` header, and they end with a `replyComplete` message
  (Spring's `GenericMessagingTemplate` has no stream request); a `null`
  element sends nothing.
