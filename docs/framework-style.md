# The framework's code style

How the packages of the framework themselves are written. It is Dart's
own newest style, taken as far as it goes: primary constructors, fields
declared where they are given, a comma that keeps a list in a column.

[`spring_messaging_core`](../framework/core/spring_messaging_core) is the
reference package: every example below is its code, and when this page
does not answer a question, the way that package does it is the answer.
The other packages are rewritten to it one at a time. An application
keeps the simpler [application style](style.md).

## Use it

A package in the style needs Dart 3.14 (`sdk: ^3.14.0`) and includes the
style's file, [`framework-style/analysis_options.yaml`](framework-style/analysis_options.yaml),
from its own `analysis_options.yaml`:

```yaml
include: ../../../docs/framework-style/analysis_options.yaml

formatter:
  page_width: 80
  trailing_commas: preserve
```

The formatter's options are repeated because pub.dev formats a published
package with its own file alone. The root `analysis_options.yaml`
includes the same file, and switches the constructor rules off for the
packages not rewritten yet.

After every change, from the root of the repository:

```sh
dart run tool/trailing_commas.dart
dart format framework/core/spring_messaging_core
dart analyze --fatal-infos framework/core/spring_messaging_core
dart run tool/api_docs.dart
```

then the tests of the package. `tool/trailing_commas.dart` and
`tool/api_docs.dart` keep the two rules the analyzer cannot check, the
[trailing commas](#trailing-commas) and the [doc comments](#doc-comments),
in every package in the style; `dart test tool/test` holds CI to both.

### Rewriting a package

1. `sdk: ^3.14.0` in its `pubspec.yaml`, the `include` above in its
   `analysis_options.yaml`.
2. `dart fix --apply <directory>` for `lib`, `test` and `example`, one
   directory a run: it writes the primary constructors.
3. By hand, what the fix leaves: a comment that stood over a constructor
   moves to the class or to the parameter it describes; of several
   generative constructors the most general becomes the primary one, and
   the others redirect to it (`new forChannel(...) : this(...)`); a
   class with only static members gets no constructor it did not have.
4. One public class a file, the trailing commas, `dart format`.
5. Every public name read again: [names](#names) are part of the
   rewrite, and a package not on pub.dev yet renames freely.

## What the style's file sets

It includes `very_good_analysis`, with strict casts, strict inference and
strict raw types (the generator and the container read types, so a
silent `dynamic` hides a mistake until run time), and leaves the
generated `*.spring.dart` files out.

Switched on, beyond that set:

| Rule | What it asks |
|---|---|
| `use_primary_constructors` | every class and enum declares its constructor in its header: `class Point(...)`, `enum Color()` |
| `use_declaring_parameters` | a field given to the constructor is declared there: `final int x` among the parameters |
| `unnecessary_primary_constructor_body` | no `this;` that does nothing |
| `unnecessary_type_name_in_constructor` | `new named(...)` and `factory named(...)`, not `Point.named(...)` |
| `empty_container_bodies` | `class Empty();`, not `class Empty() {}` |
| `initialize_in_field_declaration` | a field computed from the parameters is initialized where it is declared |
| `use_null_aware_elements` | `[?maybe]`, not `[if (maybe != null) maybe]` |
| `require_trailing_commas` | a list that is split ends with a comma |

Switched off, each for a reason:

| Rule | Why it is off |
|---|---|
| `public_member_api_docs` | it asks every primary constructor for a comment of its own, which could only stand over a `this;` written to carry it; [`tool/api_docs.dart`](../tool/api_docs.dart) asks the rest of what it would |
| `avoid_returning_this` | Spring's fluent APIs return `this` by design (`HttpSecurity` and its configurers) |
| `avoid_positional_boolean_parameters` | public API kept as Spring's (`setAuthenticated(bool)`) |
| `prefer_constructors_over_static_methods` | Spring's static factories are public API (`Binder.get(environment)`) |
| `avoid_equals_and_hash_code_on_mutable_classes` | it needs `@immutable` of `package:meta`, which the runtime packages do not depend on ([dependencies](dependencies.md)) |
| `avoid_catching_errors` | the framework catches errors at its boundaries on purpose: SpEL turns them into its exceptions, a security check denies instead of crashing |
| `unnecessary_lambdas` | SpEL and the generated code call functions through `Function.apply` and rely on their exact signature |
| `avoid_types_on_closure_parameters` | it contradicts strict inference: without its types a closure's parameters are `dynamic` where the context gives none |

## Classes

**The constructor is in the header, and declares the fields it is
given.** A class without a body ends with `;`.

```dart
final class const Header(
  /// The header's name.
  final String name,
);
```

**A parameter that is no field is written without `final`, and the
field made from it is initialized where it is declared.**

```dart
base class GenericMessage<T>(
  /// What the message carries.
  final T payload, [
  Map<String, Object?> headers = const {},
]) {
  /// What is known about the message: its destination, the channel of
  /// its reply, whatever its protocol adds.
  final MessageHeaders headers = MessageHeaders(headers);
```

**What the constructor does beyond its fields is the `this` body:** an
initializer list, or a block that runs once.

```dart
final class const JsonMessageConverter(
  /// Reads and writes the JSON.
  final ObjectMapper objectMapper, {
  super.strictContentTypeMatch,
  super.serializedPayloadType,
}) extends AbstractMessageConverter {
  this : super(const ['application/json', 'application/*+json']);
```

```dart
class ChatBot(
  ChatConnection connection,
  final ExecutorSubscribableChannel _chatLines,
) {
  this {
    connection.listen(_onLine);
  }
```

**Another constructor is `new name` or `factory name`**, and redirects
to the primary one.

```dart
  new forChannel(
    MessageChannel channel, {
    MessageConverter messageConverter = const SimpleMessageConverter(),
    Duration? receiveTimeout = const Duration(seconds: 30),
    bool throwExceptionOnLateReply = false,
  }) : this(
         destinationResolver: _SingleChannelResolver(channel),
         messageConverter: messageConverter,
         receiveTimeout: receiveTimeout,
         throwExceptionOnLateReply: throwExceptionOnLateReply,
       );
```

```dart
  factory parse(String pattern, {String separator = '/'}) =>
      _PatternParser(pattern, separator).parse();
```

**A class says how it may be used.** What an application implements is
an `abstract interface class`; what it mixes in to override a part of
is an `abstract mixin class` whose methods do nothing; what it extends
is `base`; everything else is `final`, and `const` wherever it can be.

```dart
abstract interface class MessageChannel() {
```

```dart
abstract mixin class ChannelInterceptor() {
```

```dart
final class const SimpleMessageConverter() implements MessageConverter {
```

**One public class a file**, the file named after it
(`generic_messaging_template.dart`), exported by name from the package's
library. With the class may live what belongs to it alone: the function
type its method returns (`MessageArgument` beside
`MessageArgumentResolver`), an extension on it, its private helpers. The
annotations of a package share `annotations.dart`, and its exceptions
one file. A folder is a part of the package (`channel/`, `converter/`,
`handler/`), not a kind of class.

## Trailing commas

**A list of three or more ends with a comma**: arguments, parameters,
the elements of a list, a set, a map or a record. With
`trailing_commas: preserve` the formatter then keeps it one item a line;
a list of one or two stays on its line when it fits.

```dart
    final messageHandler = MethodMessageHandler(
      beanFactory: context.context.beanFactory,
      argumentResolvers: const [ChatterArgumentResolver()],
      interceptors: const [LimitInterceptor()],
    );
```

```dart
  String hello(Chatter chatter) => 'Hello, ${chatter.name}!';
```

No lint does this (`require_trailing_commas` only looks at a list that is
split already), so [`tool/trailing_commas.dart`](../tool/trailing_commas.dart)
adds the commas, and `dart format` follows it. An editor can run it on
save: `dart run tool/trailing_commas.dart --stdin`.

A call of three arguments takes five lines, so a helper that a test or
an example calls many times takes one or two.

## Names

- A name says what the thing is to the one who uses it, in the words of
  its domain: `MessageInterception`, `destinationSeparator`,
  `candidatesFor(routingKey)`. No abbreviations, and no `Impl`, `Helper`,
  `Manager`, `Utils` or `Data`.
- A method is a verb (`bind`, `handleMessage`), a property a noun, a
  `bool` a statement that is true or false (`expectsReplyStream`,
  `destinationIsRoutingKey`), a collection a plural, a function that
  derives one thing from another `xOf(y)` (`requestFailureOf(reply)`).
- Two things that differ have names that differ: the header's name is
  `MessageHeaders.destinationHeader`, its value `headers.destination`.
- Spring's name is kept where the thing is Spring's
  (`ExecutorSubscribableChannel`, `convertSendAndReceive`), unless it
  names a Java library or says something that is not true here.
- A test is named by the behaviour it shows, as a sentence: `'a removed
  interceptor is asked no more'`,
  `aHandlerTakesTheSubtypesOfItsType()`.

## Doc comments

**Every public member has a `///` comment** that says what it is for,
in a sentence somebody who does not know the code understands. A
primary constructor is described by its class, and each field it
declares by a comment of its own, over the parameter. A member that
overrides needs none.

A type an application uses also shows itself in use, and ends with its
counterpart in Spring: what it is there, and, where the two differ,
what differs and why.

````dart
/// A channel that hands each message to every subscriber: in the call to
/// `send` without an [executor] (a subscriber's failure is the send's,
/// thrown), or each as a task of the [executor] (`send` returns at once;
/// a failure goes, as an [ErrorMessage], to the error channel of the
/// message, else to the executor, which logs it).
///
/// ```dart
/// final channel = ExecutorSubscribableChannel(name: 'notes')
///   ..subscribe(messageHandler);
/// await channel.send(GenericMessage('buy milk'));
/// ```
///
/// Spring (Java):
/// `org.springframework.messaging.support.ExecutorSubscribableChannel`.
final class ExecutorSubscribableChannel({
````

A `//` comment says why, where the code cannot: never what the next line
does. The example in a doc comment is written in this style too, fits
80 columns with its `///`, and uses the names of the package's other
examples (the notes of `notes/add`).

## Extension points are asked once

What an application or a protocol adds to the framework is asked at
start, once for each thing it may concern, and answers with what runs
later, or with `null`: not mine. What is wrong goes into `problems` as a
plain sentence; the framework names the place and reports them all
together.

```dart
abstract interface class MessageArgumentResolver() {
  /// How [parameter] is filled from each message, or `null` when this
  /// resolver does not fill it. A parameter it fills but that is declared
  /// wrongly goes into [problems], which stop the start; the report names
  /// the endpoint, so a problem says only what is wrong.
  MessageArgument? bind(IntrospectedParameter parameter, List<String> problems);
}
```

So nothing is looked up, and no annotation is read, for a message; an
extension that does not concern a handler costs it nothing; and a
mistake stops the start with the whole list, instead of failing the
first message that meets it:

```text
Invalid message handlers:
  - BrokenController.result: returns String, which no return value handler takes
  - Ambiguous mapping: BrokenController.sound and BrokenController.same both map @MessageMapping('broken/same')
```

The built-in implementations use the same extension point, a new case
is a new implementation, and no class asks what kind of thing it was
given ([application style](style.md#infrastructure-is-extensible-and-reusable)).

## What runs for every message, request or frame

- **Decide at start.** Sort once, index by the key a message is found
  by, keep what an annotation says in a field.
- **Wait only for what is asynchronous.** An extension point returns a
  `FutureOr`, and a value that is already there is not awaited: an
  `await` gives the turn away even then.

  ```dart
        final proceeds = interception.preHandle(routed);
        if (!(proceeds is Future<bool> ? await proceeds : proceeds)) {
          return true;
        }
  ```

- **A failure of something that returns a `Future` or a `Stream` comes
  through it**, never thrown before it is returned: the one who waits is
  the one who catches.
- **Measure.** The package keeps a benchmark of its hot paths
  (`benchmark/`), and a change of one says in the CHANGELOG what it
  took before and after.

## Tests

- One application for the tests of a package (`test/app/`): a class of
  beans for each thing the tests ask about, named after it
  (`replies_controller.dart` for `replies_test.dart`).
- A test file for each behaviour of the package, in the folder of the
  part it tests. Both ways to write a test are used: a
  `@SpringBootTest` class with `@Test()` methods, and `springBootTest(...)`
  with `test(...)`.
- What only a start can refuse has its own module of beans, each wrong
  in one way, and one test that pins the whole report (`test/broken/`).
- An `await` is a statement or the whole right side of a declaration,
  then comes the `expect`.

  ```dart
    final reply = await _replyFrom('failing/format');
    expect(reply, 'malformed: not a note');
  ```

- A test that passes whatever the code does is no test: the tests of the
  reference package were checked by changing its code one small way at
  a time, until every change failed one of them.
