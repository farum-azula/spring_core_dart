// The application's own annotations whose fields hold SpEL. Each field
// carries @SpelAttribute: the build compiles its expressions with the types
// of the method that carries the annotation, and a misspelled name is a
// build error.
import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Keeps the elements of a collection for which an expression is true;
/// `filterObject`, a name of the root object [KeepWhereRoot], is the
/// element. `@KeepWhere(...)` filters what the
/// method returns, `@KeepWhere.arguments(...)` the collection it is given
/// (the parameter [elementsOf] names, when it has several).
class KeepWhere {
  /// Filters the collection the method returns.
  const KeepWhere(String this.result) : arguments = null, elementsOf = null;

  /// Filters the collection argument of the method.
  const KeepWhere.arguments(String this.arguments, {this.elementsOf})
    : result = null;

  /// The test of an element of the result.
  @SpelAttribute(
    root: KeepWhereRoot,
    rootValues: {'filterObject': SpelValue.resultElement},
  )
  final String? result;

  /// The test of an element of the argument.
  @SpelAttribute(
    root: KeepWhereRoot,
    rootValues: {'filterObject': SpelValue.argumentElement},
    elementsOf: 'elementsOf',
  )
  final String? arguments;

  /// The name of the parameter whose elements are filtered; `null` for the
  /// method's only collection parameter.
  final String? elementsOf;
}

/// The root object of the expressions of [KeepWhere]: a bare
/// `filterObject` is the element being tested. The build types it as an
/// element of the collection (`rootValues`); `@Introspected` lets the
/// interpreter read it.
@Introspected()
class KeepWhereRoot {
  const KeepWhereRoot(this.filterObject);

  final Object? filterObject;
}

/// Records a call in the audit log when [condition] is true before the
/// call, unless [unless] is true after it (`#result` is what the method
/// returned).
///
/// `@BeanMethodAnnotation()` lists the methods that carry it in
/// `BeanDefinition.annotatedMethods`, for the code that calls them itself
/// (`AuditedCommands`); an aspect needs no marker.
@BeanMethodAnnotation()
class Audited {
  const Audited({this.condition, this.unless});

  /// Whether the call is recorded, before it runs; `null` for every call.
  @SpelAttribute()
  final String? condition;

  /// Whether a call that returned is left out; `null` for none.
  @SpelAttribute(variables: {'result': SpelValue.result})
  final String? unless;
}

/// Refuses a second call whose [key] is the same.
class Idempotent {
  const Idempotent({required this.key});

  /// The key of the call.
  @SpelAttribute()
  final String key;
}
