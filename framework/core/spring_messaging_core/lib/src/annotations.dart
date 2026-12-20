import 'package:spring_core_dart/spring_core_dart.dart'
    show BeanMethodAnnotation;

/// Maps a method of a `@Controller` bean to the messages whose
/// destination matches [destination] (`notes/{id}`); without one, to
/// what the route compilers decide for an annotation of this kind.
///
/// The mappings of a messaging protocol extend it (a bot's commands and
/// callbacks), as `@GetMapping` extends `@RequestMapping`.
///
/// ```dart
/// @Controller()
/// class Notes {
///   @MessageMapping('notes/{id}/done')
///   void done(@DestinationVariable() int id) => store.markDone(id);
/// }
/// ```
///
/// Spring (Java): `@MessageMapping("notes/{id}/done")`.
@BeanMethodAnnotation()
class MessageMapping {
  /// The messages of [destination].
  const MessageMapping([this.destination]);

  /// The destination pattern: `{name}` takes a segment, `{name:regex}`
  /// one matching the expression, `*` at the end the rest.
  final String? destination;
}

/// The parameter takes the message's payload, converted to its type
/// (and checked with `@Valid()`). A parameter that nothing else fills
/// takes the payload too.
///
/// Spring (Java): `@Payload`.
class Payload {
  /// The payload.
  const Payload();
}

/// The parameter takes the variable [name] of the matched destination
/// pattern (by default the parameter's name), converted to its type.
///
/// Spring (Java): `@DestinationVariable`.
class DestinationVariable {
  /// The variable [name].
  const DestinationVariable([this.name]);

  /// The variable's name; `null`: the parameter's.
  final String? name;
}

/// The parameter takes the message's header [name], converted to its
/// type; a missing header is `null` (or the parameter's default).
///
/// Spring (Java): `@Header`.
class Header {
  /// The header [name].
  const Header(this.name);

  /// The header's name.
  final String name;
}

/// The parameter (a `MessageHeaders` or a `Map`) takes every header.
///
/// Spring (Java): `@Headers`.
class Headers {
  /// Every header.
  const Headers();
}

/// Marks a method that handles the exceptions of message handlers: of
/// its controller's handlers, or of every controller's in a
/// `@ControllerAdvice` bean. [value] lists the exception types; empty,
/// the type of its exception parameter, which its subtypes match too.
///
/// Spring (Java): `@MessageExceptionHandler`.
@BeanMethodAnnotation()
class MessageExceptionHandler {
  /// Handles the exceptions of [value] (or of its parameter's type).
  const MessageExceptionHandler([this.value = const []]);

  /// The exception types handled, matched by their exact runtime type: a
  /// subtype does not match, because Dart cannot test whether one `Type`
  /// is a subtype of another at runtime. Use an exception parameter to
  /// match subtypes. Empty: the parameter's type decides.
  final List<Type> value;
}

/// Sends the result of a message handler on: to the message's reply
/// channel when it has one (a request's, `sendAndReceive`), else to each
/// destination of [value] through the messaging template. On a
/// `@Controller` class, it is that of every handler of the class without
/// one of its own. A `null` result sends nothing; a message, as it is;
/// anything else is converted by the template's message converter.
///
/// ```dart
/// @MessageMapping('notes/add')
/// @SendTo(['notes/added'])
/// Note add(@Payload() NewNote note) => store.add(note);
/// ```
///
/// Spring (Java): `@SendTo("notes/added")`.
class SendTo {
  /// The result goes to [value] (and to a request's reply channel first).
  const SendTo([this.value = const []]);

  /// The destinations' names; empty: only a reply channel, and a message
  /// without one fails with a `DestinationResolutionException`.
  final List<String> value;
}

/// A protocol's own kind of `@ControllerAdvice`, as a bot's
/// `@BotControllerAdvice` is: its beans take the exceptions of the
/// handlers of a `MethodMessageHandler` that names the kind in its
/// `adviceKinds` (the protocol's), and of no other. So the application's
/// handler of plain `@MessageMapping`s, or another protocol's, does not
/// read them, nor check their results at start. A plain
/// `@ControllerAdvice` is every handler's.
///
/// ```dart
/// class BotControllerAdvice extends ControllerAdvice
///     implements ProtocolAdvice {
///   const BotControllerAdvice([super.name]);
/// }
/// ```
///
/// Spring (Java): none; every handler of Spring's protocols takes every
/// `@ControllerAdvice`, and an unhandled result fails only when it comes.
abstract interface class ProtocolAdvice {}
