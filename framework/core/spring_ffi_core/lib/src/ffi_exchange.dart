/// Marks an interface whose methods call the functions of a compiled
/// module, and names a function of one's own on a method: declarative
/// calls written by the generator on `FfiTemplate`.
///
/// On the interface, [value] is the module's name, a key of
/// `spring.ffi.modules`. On a method, [value] is the function's name, any
/// text; without it the function's name is the method's in `snake_case`
/// (`countTo` calls `count_to`), as Rust names its functions.
///
/// ```dart
/// @FfiExchange('effects')
/// abstract interface class Effects {
///   Future<Uint8List> grayscale(Uint8List picture);
///
///   @FfiExchange('blur-v2')
///   Future<Uint8List> blur(Uint8List picture, Blur blur);
///
///   Stream<Uint8List> pulse(Uint8List picture, Pulse pulse);
/// }
/// ```
///
/// The interface is a bean; its calls go through `FfiTemplate`:
///
/// - a parameter is the argument of its name in `snake_case`: a
///   `Uint8List` as a binary part, any other value as JSON through the
///   `ObjectMapper`;
/// - a method returns a `Future<T>` (`Future<void>` for nothing, a
///   `Future<Uint8List>` for bytes) or, for a function whose result is a
///   stream, a `Stream<T>`;
/// - the build fails for a module the configuration does not name, two
///   methods calling one function, and a method that returns anything
///   else.
///
/// Spring (Java): the place of `@HttpExchange`: an interface whose calls
/// the framework implements on its imperative client.
final class FfiExchange {
  /// The module of an interface, or the function of a method.
  const FfiExchange(this.value);

  /// The module's name (on an interface) or the function's (on a
  /// method).
  final String value;
}
