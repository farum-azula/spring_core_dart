import 'package:spring_boot_dart/spring_boot_dart.dart';
// Framework metadata of the expression roots, which spring_core_dart does
// not export.
// ignore: implementation_imports
import 'package:spring_core_dart/src/expression/spel_members.dart';

/// What the `key`, `condition` and `unless` expressions of a cache
/// operation read besides the arguments and `#result`: the root object of
/// their evaluation (`#root.methodName`, or `methodName` alone), and of the
/// `SpelInput` their compiled form gets.
///
/// ```dart
/// // The compiled form of the key "methodName + '-' + #p0", written by
/// // hand for a CacheableOperation.
/// CacheableOperation(
///   name: 'Books.find',
///   cacheNames: ['books'],
///   key: "methodName + '-' + #p0",
///   compiledKey: (input) =>
///       '${(input.root! as CacheExpressionRoot).methodName}-'
///       '${input.arguments[0]}',
/// );
/// ```
///
/// Spring (Java): `CacheExpressionRootObject`.
@SpelMembers(
  compiled: {'method', 'methodName', 'args', 'target', 'targetClass', 'caches'},
)
final class CacheExpressionRoot {
  /// The root of one call of [method] on [target] with [args], for an
  /// operation on the caches named [caches].
  const CacheExpressionRoot({
    required this.method,
    required this.args,
    required this.target,
    required this.caches,
  });

  /// The names an expression reads on it, which no
  /// `EvaluationContextExtension` gives instead.
  static const names = {
    'method',
    'methodName',
    'args',
    'target',
    'targetClass',
    'caches',
  };

  /// The method called (`#root.method.name`).
  final MethodSignature method;

  /// The method's name.
  String get methodName => method.name;

  /// The arguments of the call, in the order of the parameters.
  final List<Object?> args;

  /// The bean whose method is called.
  final Object target;

  /// The name of the bean's class.
  String get targetClass => method.targetType;

  /// The names of the operation's caches.
  final List<String> caches;
}
