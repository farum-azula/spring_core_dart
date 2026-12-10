// Framework metadata, not part of the public API: `expression.dart` does
// not export it. The framework's root classes (`MethodSignature`, Spring
// Security's expression root, the cache's) say with it which of their
// members expressions may use; the build reads it to compile them.

/// The members of one of the framework's classes that expressions may
/// use: the build compiles [compiled] through the class, leaves
/// [interpreted] to the interpreter (names its accessors give, such as an
/// alias or a function of any number of arguments), and refuses every
/// other member the class declares, as the interpreter cannot read it.
///
/// It governs the members the class declares and inherits; those a
/// subclass adds are not restricted.
///
/// ```dart
/// // Expressions read a user's name, never its password.
/// @SpelMembers(compiled: {'username', 'authorities'})
/// abstract interface class Account {
///   String get username;
///   String get password;
///   List<String> get authorities;
/// }
/// ```
final class SpelMembers {
  /// The members expressions may use.
  const SpelMembers({this.compiled = const {}, this.interpreted = const {}});

  /// The members the build compiles through the class.
  final Set<String> compiled;

  /// The names the interpreter answers that the build leaves to it.
  final Set<String> interpreted;
}
