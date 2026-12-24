import 'package:spring_core_dart/spring_core_dart.dart';

/// Maps a method of a `@Controller()` bean to the messages whose
/// destination matches [destination]; without one, to every message no
/// other mapping takes.
///
/// The mappings of a messaging protocol extend it (a bot's commands and
/// callbacks), as `@GetMapping()` extends `@RequestMapping()`.
///
/// ```dart
/// @Controller()
/// class NotesController(final NoteStore _notes) {
///   @MessageMapping('notes/{id}/done')
///   void done(@DestinationVariable() int id) => _notes.markDone(id);
/// }
/// ```
///
/// Spring (Java): `@MessageMapping("notes/{id}/done")`.
@BeanMethodAnnotation()
class const MessageMapping([
  /// The destination pattern: `{name}` takes a segment, `{name:regex}`
  /// what matches the expression, `*` at the end the rest.
  final String? destination,
]);

/// The parameter takes the payload of the message, converted to its type
/// (and checked, with `@Valid()`). A parameter that nothing else fills
/// takes the payload too.
///
/// Spring (Java): `@Payload`.
final class const Payload();

/// The parameter takes a variable of the matched destination pattern,
/// converted to its type.
///
/// Spring (Java): `@DestinationVariable`.
final class const DestinationVariable([
  /// The variable's name; `null`: the parameter's.
  final String? name,
]);

/// The parameter takes a header of the message, converted to its type.
/// The parameter itself says what a message without the header gets: a
/// nullable one `null`, a named one its default, any other a
/// `MessageHandlingException`.
///
/// ```dart
/// @MessageMapping('notes/add')
/// void add(String text, @Header('author') String? author) {}
/// ```
///
/// Spring (Java): `@Header`, whose `required` and `defaultValue`
/// attributes are the parameter's own type and default here.
final class const Header(
  /// The header's name.
  final String name,
);

/// The parameter (a `MessageHeaders` or a `Map<String, Object?>`) takes
/// every header.
///
/// Spring (Java): `@Headers`.
final class const Headers();

/// Marks a method that handles the exceptions of message handlers: of
/// its controller's handlers, or of every controller's in a
/// `@ControllerAdvice()` bean. It takes the exceptions of `T` and of its
/// subtypes; without `T`, of the type of its exception parameter. For
/// several types, the annotation is given several times. Of the handlers
/// that take an exception, the one of the most specific type is called.
///
/// ```dart
/// @MessageExceptionHandler<HttpException>()
/// @MessageExceptionHandler<TimeoutException>()
/// String unavailable() => 'Try again later';
///
/// @MessageExceptionHandler()
/// String malformed(FormatException error) => error.message;
/// ```
///
/// Spring (Java):
/// `@MessageExceptionHandler({TimeoutException.class, HttpException.class})`.
/// A Dart `Type` object cannot be asked whether an error is of it, a
/// type argument can (`error is T`): so the type is a type argument, and
/// an annotation has one.
@BeanMethodAnnotation()
final class const MessageExceptionHandler<T extends Object>() {
  /// The type of the exceptions handled; that of `Object` when the
  /// method's exception parameter decides.
  TypeInfo<T> get exceptionType => ClassType<T>();
}

/// Sends the result of a message handler on: to the reply channel of the
/// message when it has one (a request's, `sendAndReceive`), else to each
/// of [destinations] through the messaging template. On a `@Controller()`
/// class, it is that of every handler of the class without one of its
/// own. A message goes as it is; anything else is converted by the
/// template's message converter. A `null` result sends nothing to a
/// destination, and answers a request at once, with a message without a
/// payload.
///
/// A destination may take the variables of the handler's own: a
/// `{name}` in it is the destination variable `name` of the message.
/// Whatever stands in braces is such a name, as in the pattern of a
/// mapping, so a property placeholder (`${app.feed}`) is none a
/// destination takes: the build refuses a name its mapping has not.
///
/// ```dart
/// @SendTo(['rooms/{room}/said'])
/// @MessageMapping('rooms/{room}/say')
/// Line say(@Payload() NewLine line) => _lines.add(line);
/// ```
///
/// Spring (Java): `@SendTo("rooms/{room}/said")`.
final class const SendTo([
  /// The names of the destinations; empty: only a reply channel, and a
  /// message without one fails with a `DestinationResolutionException`.
  final List<String> destinations = const [],
]);

/// A protocol's own kind of `@ControllerAdvice()`, as a bot's
/// `@BotControllerAdvice()` is: its beans take the exceptions of the
/// handlers of a `MethodMessageHandler` that names the kind in its
/// `protocolAdviceTypes` (the protocol's), and of no other. So the
/// application's handler of plain `@MessageMapping()` methods, or another
/// protocol's, neither reads them nor checks their results at start. A
/// plain `@ControllerAdvice()` is every handler's.
///
/// ```dart
/// class const BotControllerAdvice([super.name]) extends ControllerAdvice
///     implements ProtocolAdvice;
/// ```
///
/// Spring (Java): none; every handler of Spring's protocols takes every
/// `@ControllerAdvice`, and a result nothing handles fails only when it
/// comes.
abstract interface class ProtocolAdvice();
