import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart'
    show A2uiReturnType, AllowedCallers, ValidationResult;
import 'package:spring_boot_dart/spring_boot_dart.dart'
    show BeanMethodAnnotation, ListType, MapType, SetType, TypeInfo;

/// A function of the application's A2UI catalog: what the surfaces the
/// model writes may call by its [name], with arguments of the
/// `@Introspected` class [A], for a value of [R].
///
/// A2UI calls a catalog function from a surface's own dynamic values, its
/// checks and its actions: a `{"@call": "lateFee", "args": {"days": 3}}`
/// in a text, `lateFee(days=3)` in Express. That is the renderer calling
/// it, with no round trip to the model, the only caller [allowedCallers]
/// lets in by default (`AllowedCallers.rendererOnly`, as in A2UI). With
/// `AllowedCallers.rendererOrAgent` or `AllowedCallers.agentOnly` the
/// model may also ask the renderer to run it (A2UI's
/// `callRendererFunction`), and gets the result in its next turn: what an
/// agent on a server asks of the device the UI runs on.
///
/// The catalog reads the call's arguments into an instance of [A] with its
/// `ObjectMapper`, and checks [A]'s constraints with its `BeanValidator`
/// before [function] runs: arguments that cannot be read, or break a
/// constraint, fail the call (`INVALID_FUNCTION_CALL` for the model), and
/// [function] does not run. What the model is told of the arguments is
/// [A]'s JSON schema in A2UI's types, as for a component's data: each
/// field's `@JsonPropertyDescription` describes it, and its constraints
/// are added to that description (`It must satisfy {"maximum":365}.`).
///
/// [function] may return a `Future`, which A2UI waits for. A value of an
/// `@Introspected` class goes out as its JSON; a `String`, a number, a
/// `bool`, a list, a map and a `ValidationResult` (the result of a check)
/// as they are. A failure of [function], thrown or of its future, is
/// reported with its stack trace to the catalog's `reportFailure` (the
/// log, or `FlutterError.reportError` in a Flutter app), and the
/// caller gets only a message: an `A2uiError`'s or an `Exception`'s own
/// text (without its type), and for anything else (an `Error`, a bug)
/// `The function <name> failed.`. A stack trace never goes to the model.
///
/// The model writes [name], which must be an A2UI identifier (a letter or
/// `_` first, then letters, digits or `_`), unique in the catalog and not
/// a function of A2UI's basic catalog (`formatString`, `required`...);
/// [A] must be an `@Introspected` class with a constructor, its property
/// names A2UI identifiers. Each of these fails the catalog at start with a
/// `StateError`.
///
/// ```dart
/// @Introspected()
/// @JsonClassDescription('The late fee of a book returned late')
/// class LateFee {
///   const LateFee({required this.days});
///
///   @JsonPropertyDescription('How many days late the book is')
///   @Min(0)
///   @Max(365)
///   final int days;
/// }
///
/// @Configuration()
/// class LibraryFunctions {
///   @Bean()
///   A2uiFunction<LateFee, String> lateFee() => A2uiFunction(
///     'lateFee',
///     (fee) => '€${(fee.days * 0.25).toStringAsFixed(2)}',
///   );
/// }
/// ```
///
/// A method of a bean annotated `@A2uiFunctionMapping()` is the same
/// function, written for it. More: the README's "Functions".
final class A2uiFunction<A extends Object, R extends Object?> {
  /// The function [name] that [function] runs.
  ///
  /// - [description]: what the model is told the function does; [A]'s
  ///   `@JsonClassDescription` by default (none without one).
  /// - [returnType]: the type of its value in the catalog; by default
  ///   [R]'s: `string` for a `String`, `number` for a number, `boolean`
  ///   for a `bool`, `array` for a list or a set, `object` for a map or an
  ///   `@Introspected` class, `validationResult` for a `ValidationResult`,
  ///   `void` for `void` and `Null`, and `any` otherwise.
  /// - [allowedCallers]: who may call it; the renderer alone by default.
  const A2uiFunction(
    this.name,
    this.function, {
    this.description,
    this.returnType,
    this.allowedCallers = AllowedCallers.rendererOnly,
  }) : _argsType = null,
       _resultType = null,
       _returnsVoid = false;

  /// The function of a bean's `@A2uiFunctionMapping` method: its arguments
  /// are an `argsType`, its value a `resultType` (`returnsVoid` for none).
  /// The starter makes it; an application does not.
  const A2uiFunction.method(
    this.name,
    this.function, {
    required Type this._argsType,
    required this._resultType,
    required this._returnsVoid,
    this.description,
    this.returnType,
    this.allowedCallers = AllowedCallers.rendererOnly,
  });

  /// The name the model writes in a call: `{"@call": "<name>"}`.
  final String name;

  /// Runs the function: gets the arguments, read as an [A] and checked, and
  /// returns its value or a `Future` of it.
  final FutureOr<R> Function(A args) function;

  /// What the function does, as the model is told, or `null` for [A]'s
  /// `@JsonClassDescription`.
  final String? description;

  /// The type of the function's value in the catalog, or `null` for the
  /// type of [R].
  final A2uiReturnType? returnType;

  /// Who may call the function: the renderer alone
  /// (`AllowedCallers.rendererOnly`, the default), also the model
  /// (`rendererOrAgent`), or the model alone (`agentOnly`).
  final AllowedCallers allowedCallers;

  final Type? _argsType;
  final TypeInfo<Object?>? _resultType;
  final bool _returnsVoid;

  /// [A], the class of the arguments.
  Type get argsType => _argsType ?? A;

  /// Calls [function] with [args], which must be an [A]. The catalog calls
  /// it once [args] is read and checked.
  FutureOr<Object?> call(Object args) => function(args as A);

  /// The type of the function's value: [returnType], else the type of its
  /// value's class; [introspected] tells whether a class is an
  /// `@Introspected` one (an `object`). The catalog calls it; an
  /// application does not.
  A2uiReturnType returnTypeOf(bool Function(Type type) introspected) {
    if (returnType case final type?) {
      return type;
    }
    if (_argsType != null) {
      return _returnsVoid
          ? A2uiReturnType.void_
          : _ofInfo(_resultType, introspected);
    }
    return _ofGeneric(introspected);
  }

  A2uiReturnType _ofGeneric(bool Function(Type type) introspected) {
    bool isA<T>() => <R>[] is List<T>;
    if (R == _Void || R == Null) {
      return A2uiReturnType.void_;
    }
    if (isA<String?>()) {
      return A2uiReturnType.string;
    }
    if (isA<num?>()) {
      return A2uiReturnType.number;
    }
    if (isA<bool?>()) {
      return A2uiReturnType.boolean;
    }
    if (isA<ValidationResult?>()) {
      return A2uiReturnType.validationResult;
    }
    if (isA<Iterable<Object?>?>()) {
      return A2uiReturnType.array;
    }
    if (isA<Map<Object?, Object?>?>() || introspected(R)) {
      return A2uiReturnType.object;
    }
    return A2uiReturnType.any;
  }

  static A2uiReturnType _ofInfo(
    TypeInfo<Object?>? info,
    bool Function(Type type) introspected,
  ) => switch (info) {
    null => A2uiReturnType.any,
    ListType() || SetType() => A2uiReturnType.array,
    MapType() => A2uiReturnType.object,
    _ when info.type == String => A2uiReturnType.string,
    _ when info.type == int || info.type == double || info.type == num =>
      A2uiReturnType.number,
    _ when info.type == bool => A2uiReturnType.boolean,
    _ when info.type == ValidationResult => A2uiReturnType.validationResult,
    _ when introspected(info.type) => A2uiReturnType.object,
    _ => A2uiReturnType.any,
  };
}

typedef _Void = void;

/// Makes a public method of a bean a function of the application's A2UI
/// catalog: the starter makes it an `A2uiFunction` whose arguments are
/// the method's one parameter, an `@Introspected` class, and whose value
/// is the method's result (or its `Future`'s), as `A2uiFunction` describes.
///
/// ```dart
/// @Introspected()
/// @JsonClassDescription('The late fee of a book returned late')
/// class LateFee {
///   const LateFee({required this.days});
///
///   @Min(0)
///   @Max(365)
///   final int days;
/// }
///
/// @Component()
/// class Fees {
///   @A2uiFunctionMapping()
///   String lateFee(LateFee fee) => '€${(fee.days * 0.25).toStringAsFixed(2)}';
/// }
/// ```
///
/// The build fails, naming what to change, for the annotation on a method
/// of a class that is no bean, on a private, static or abstract method, a
/// getter or a setter; for a method without exactly one required
/// positional parameter, or whose parameter is no `@Introspected` class;
/// for a method returning a `Stream`; for a name that is no A2UI
/// identifier, a function of A2UI's basic catalog, or the name of another
/// function of the module. More: the README's "Functions".
@BeanMethodAnnotation()
class A2uiFunctionMapping {
  /// Marks the method as a function.
  ///
  /// - [name]: the name the model writes; the method's name by default.
  /// - [description]: what the model is told the function does; the
  ///   parameter's class's `@JsonClassDescription` by default.
  /// - [returnType]: the type of its value; by default the method's
  ///   result's, as `A2uiFunction` infers it.
  /// - [allowedCallers]: who may call it; the renderer alone by default.
  const A2uiFunctionMapping({
    this.name,
    this.description,
    this.returnType,
    this.allowedCallers = AllowedCallers.rendererOnly,
  });

  /// The name the model writes, or `null` for the method's name.
  final String? name;

  /// What the function does, or `null` for the parameter's class's
  /// `@JsonClassDescription`.
  final String? description;

  /// The type of its value, or `null` for the method's result's.
  final A2uiReturnType? returnType;

  /// Who may call it.
  final AllowedCallers allowedCallers;
}
