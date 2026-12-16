import 'package:spring_core_dart/src/expression/compiled_expression.dart';
import 'package:spring_core_dart/src/validation/constraints.dart';

/// A rule of a class written as a condition: the object is valid when the
/// SpEL [expression] is true for it. The build compiles the expression
/// into the class's description, so no interpreter runs while validating.
///
/// The expression sees the object as `#this` (and its members as bare
/// names), and the application's beans and those the starters register as
/// `@name`. The build checks the fields, the beans and their types, and
/// that the expression gives a `bool`; any problem is a build error. Put
/// it on an `@Introspected()` class, as many times as there are rules.
///
/// - A violation is a normal error, never an exception: with [field] it is
///   on that field (`propertyPath` `endsAt`, a `FieldError` of the binding
///   result), without it on the class itself (an empty path, a global
///   error). A `@Valid()` request body that breaks it is a 400, and a
///   `@Validated()` bean's argument a `ConstraintViolationException`.
/// - When an operand of a comparison (`<`, `<=`, `>`, `>=`) is `null`, the
///   rule passes, as Bean Validation's constraints pass `null`: presence
///   is `@NotNull`'s job. `==` and `!=` compare `null` as any value, and an
///   expression that gives `null` passes too.
/// - [code] is the error code (`beforeStart`: the message codes
///   `beforeStart.meeting.endsAt`, ..., `beforeStart`), by default
///   `ValidWhen`; [message] and [groups] as every constraint's. The
///   message's `{expression}` is the expression.
///
/// ```dart
/// @Introspected()
/// @ValidWhen(
///   '#this.endsAt > #this.startsAt',
///   field: 'endsAt',
///   code: 'beforeStart',
///   message: 'must end after it starts',
/// )
/// @ValidWhen('@rooms.isOpen(#this.room)', groups: [OnBooking])
/// class Meeting {
///   DateTime? startsAt;
///   DateTime? endsAt;
///   String room = '';
/// }
/// ```
///
/// A rule in code instead of an expression is a `Validator`
/// (`Validator.forInstanceOf<Meeting>((meeting, errors) { ... })`).
///
/// Spring (Java): no counterpart in Spring or Jakarta Bean Validation. The
/// closest is Hibernate Validator's `@ScriptAssert`, which runs a script at
/// every validation and reports on the class (or `reportOn` a property):
/// ```java
/// @ScriptAssert(lang = "spel", script = "#this.endsAt > #this.startsAt",
///     reportOn = "endsAt")
/// class Meeting { ... }
/// ```
class ValidWhen extends Constraint {
  /// The rule [expression] of a class; [compiled] is the function the
  /// build writes from it into the class's description (programmatic code
  /// may give its own: a function of a `SpelInput` whose `root` is the
  /// object and whose `bean(name)` finds the beans).
  const ValidWhen(
    this.expression, {
    this.field,
    this.code,
    super.message,
    super.groups,
    this.compiled,
  });

  /// The condition, a SpEL expression of the object (`#this`).
  final String expression;

  /// The field a violation is reported on; `null` for the class itself.
  final String? field;

  /// The error code of a violation; `null` for `ValidWhen`.
  final String? code;

  /// The expression as the build compiled it; `null` until the build
  /// writes the class's description, which fails the validation with a
  /// [ConstraintDeclarationException].
  final CompiledExpressionFunction? compiled;

  @override
  String get name => code ?? 'ValidWhen';

  @override
  String get defaultMessage => 'must satisfy {expression}';

  @override
  Map<String, Object?> get attributes => {'expression': expression};

  @override
  void checkParameters() {
    if (compiled == null) {
      throw ConstraintDeclarationException(
        "@ValidWhen('$expression') has no compiled condition: the build "
        "writes it into the class's description. Put the class under a "
        '@ComponentScan with @Introspected() and run `dart run build_runner '
        'build`, or give compiled: a function of your own.',
      );
    }
  }

  @override
  bool isValid(Object? value) => isValidWithContext(
    value,
    ConstraintValidatorContext(
      defaultConstraintMessageTemplate: message ?? defaultMessage,
    ),
  );

  @override
  bool isValidWithContext(Object? value, ConstraintValidatorContext context) {
    final condition = compiled;
    if (value == null || condition == null) {
      checkParameters();
      return true;
    }
    final Object? result;
    try {
      result = condition(
        SpelInput(const [], root: value, beans: context.beanFactory),
      );
    } on _NullOperand {
      return true;
    }
    if (result != false) {
      return true;
    }
    if (field case final field?) {
      context
        ..disableDefaultConstraintViolation()
        ..buildConstraintViolationWithTemplate(
          context.defaultConstraintMessageTemplate,
        ).addPropertyNode(field).addConstraintViolation();
    }
    return false;
  }

  /// [value], an operand of a comparison of a compiled expression, when it
  /// is not `null`; when it is, the rule passes (the compiled code calls
  /// it, applications do not).
  static T operand<T extends Object>(T? value) =>
      value ?? (throw const _NullOperand());
}

// What ValidWhen.operand throws for a null operand: the rule passes.
final class _NullOperand implements Exception {
  const _NullOperand();
}
