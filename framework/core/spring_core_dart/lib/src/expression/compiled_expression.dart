import 'package:spring_core_dart/src/beans/bean_factory.dart';
import 'package:spring_core_dart/src/core/env/property_resolver.dart';
import 'package:spring_core_dart/src/expression/evaluation_context_extension.dart';
import 'package:spring_core_dart/src/expression/spel_parser_configuration.dart';

/// Declares that a field of an annotation holds SpEL, and what its
/// expressions see, so that the build compiles them to Dart.
///
/// A package puts it on the fields of its own annotations; nothing else is
/// needed. For every bean member that carries the annotation, the build
/// compiles the expression with the member's types: `#isbn` becomes the
/// argument as a `String`, a misspelled name or member is a build error
/// with a suggestion, and the generated code calls the compiled function
/// instead of interpreting the text at each call ([CompiledExpression]).
/// What it cannot compile (`T(...)`, selections, a value of type `Object`)
/// stays with the interpreter, which the advice still holds.
///
/// ```dart
/// // An annotation of a package whose advice evaluates `condition` before
/// // the call and `unless` after it, with the call's result as #result.
/// class Audited {
///   const Audited({this.condition, this.unless});
///
///   @SpelAttribute(root: AuditRoot)
///   final String? condition;
///
///   @SpelAttribute(root: AuditRoot, variables: {'result': SpelValue.result})
///   final String? unless;
/// }
/// ```
///
/// The advice then looks the compiled expression up in the member's
/// signature (`MethodSignature.compiledExpression`) and calls it with a
/// [SpelInput] holding the arguments, the root object and the result. The
/// compiled form is what the advice's programmatic API takes next to the
/// text (a [CompiledExpressionFunction]): the annotation compiles onto
/// that API, and code that uses the API by hand passes its own function.
///
/// Spring (Java): no equivalent; Spring's SpEL compiler turns expressions
/// into bytecode at run time, after a number of interpreted calls.
final class SpelAttribute {
  /// Declares the field it is put on as SpEL; every argument is optional.
  const SpelAttribute({
    this.root,
    this.rootValues = const {},
    this.variables = const {},
    this.arguments = true,
    this.form = SpelForm.expression,
    this.elementsOf,
    this.extendedBy = const [],
  });

  /// The class of the root object the advice evaluates the expression on
  /// (`#root`, and what a bare `name` or `method()` is a member of);
  /// `null` when the expression has no root object.
  final Type? root;

  /// Bare names of the root whose value comes from the call and has its
  /// type, read from the [SpelInput] instead of the root:
  /// `{'returnObject': SpelValue.result}` makes `returnObject` the method's
  /// result, of the method's return type.
  final Map<String, SpelValue> rootValues;

  /// Variables the advice sets from the call, by name (without `#`):
  /// `{'result': SpelValue.result}` makes `#result` the method's result.
  final Map<String, SpelValue> variables;

  /// Whether the method's arguments are variables: by name (`#isbn`) and
  /// by position (`#p0`, `#a0`).
  final bool arguments;

  /// How the text holds its expressions.
  final SpelForm form;

  /// The field of the annotation that names the parameter whose elements
  /// [SpelValue.argumentElement] are (`filterTarget`); without it, or when
  /// it is empty, the method's only collection parameter.
  final String? elementsOf;

  /// Bean types that add names to what the expressions see at run time:
  /// `[EvaluationContextExtension]` for the advice that applies the
  /// extensions. The names such a bean declares with [SpelContributes], or
  /// its root object's declared type shows, are left to the interpreter;
  /// when the build cannot see all of a bean's names, every name it does
  /// not know is left to the interpreter instead of being a build error.
  /// A name of an extension that is also a name of [root] (or of
  /// [rootValues]) is a build error: an extension must not shadow it.
  final List<Type> extendedBy;
}

/// A value of the call an expression of a [SpelAttribute] reads, with the
/// static type the build gives it.
enum SpelValue {
  /// What the method returned (the value of its `Future`), typed as the
  /// method's return type.
  result,

  /// An element of the collection the method returned (an entry of a
  /// `Map`).
  resultElement,

  /// An element of the collection argument named by
  /// [SpelAttribute.elementsOf] (an entry of a `Map`).
  argumentElement,

  /// The bean whose method is called, typed as its class.
  target,
}

/// How a [SpelAttribute]'s text holds its expressions.
enum SpelForm {
  /// The whole text is one expression: `'#isbn'`.
  expression,

  /// Text with `#{...}` expressions in it: `'#{authentication.name}/a.png'`.
  template,
}

/// Declares the names an [EvaluationContextExtension] bean adds to
/// expressions, on the extension's class: sugar that lets the build check
/// and compile the expressions around them.
///
/// The build knows the names the declared type of the extension's
/// `rootObject` shows (the members its class lets expressions use). This
/// declaration adds those its `properties`, `functions` and `customize`
/// give, and says that it gives no others. The build leaves to the
/// interpreter every expression that uses one of the extension's names,
/// and keeps compiling the others; a misspelled name is still a build
/// error. Without the declaration, an extension that overrides
/// `properties`, `functions` or `customize` may give any name, so every
/// name the build does not know is left to the interpreter instead of
/// being a build error. At the start, the application checks that the
/// extension really gives the names declared here
/// ([checkSpelContributions]).
///
/// ```dart
/// // Lets expressions call `isOwner()` and read `tenant` of an Account.
/// @SpelContributes(names: {'isOwner'}, members: {Account: {'tenant'}})
/// @Component()
/// class AccountExtension extends EvaluationContextExtension {
///   ...
/// }
/// ```
///
/// What the extension adds must not change what the build compiles: the
/// arguments, the root object's members and the members the classes have
/// keep their meaning. In method security expressions a name of Spring
/// Security's (`hasRole`, `principal`, ...) given by an extension is a
/// build error, or a start error when only the run time shows it.
final class SpelContributes {
  /// The names the bean adds; every argument is optional.
  const SpelContributes({
    this.variables = const {},
    this.names = const {},
    this.members = const {},
  });

  /// The variables and functions it sets, without `#`: its `functions`,
  /// and the variables its `customize` sets.
  final Set<String> variables;

  /// The bare names and methods it gives: its `properties` and the
  /// members of its root object. Its `extensionId` among them lets an
  /// expression name the extension (`tenant.principal`, when another
  /// extension gives `principal` too); the build leaves it to the
  /// interpreter, as the other names.
  final Set<String> names;

  /// The members its `customize` makes readable on the instances of each
  /// class (and of its subclasses): `{Jwt: {'claims', 'subject'}}`.
  final Map<Type, Set<String>> members;
}

/// What a compiled expression reads at run time: the call's [arguments],
/// the [root] object, the [result], the [element] being tested, the
/// [target] bean, the [beans], the [environment], the advice's own
/// [variables] and the [extensions].
///
/// ```dart
/// final value = compiled.evaluate(SpelInput(args, root: root));
/// ```
final class SpelInput {
  /// The input of one evaluation.
  const SpelInput(
    this.arguments, {
    this.root,
    this.result,
    this.element,
    this.target,
    this.beans,
    this.environment,
    this.variables = const {},
    this.extensions = const [],
  });

  /// The arguments of the call, in the order of the parameters.
  final List<Object?> arguments;

  /// The root object; `null` for an expression that has none.
  final Object? root;

  /// The call's result, for a variable of [SpelValue.result].
  final Object? result;

  /// The element of a collection being tested, for a variable of
  /// [SpelValue.resultElement] or [SpelValue.argumentElement].
  final Object? element;

  /// The bean whose method is called, for [SpelValue.target].
  final Object? target;

  /// Where `@name` finds beans; `null` when the advice has no bean
  /// factory.
  final BeanFactory? beans;

  /// What `@environment` reads; `null` when the advice has none.
  final PropertyResolver? environment;

  /// The advice's own variables, by name without `#` (`entityName` of a
  /// repository query).
  final Map<String, Object?> variables;

  /// The extensions the advice applies, in order.
  final List<EvaluationContextExtension> extensions;

  /// The extension of [extensions] whose id is [id].
  ///
  /// Throws a [StateError] when there is none: the build compiled the
  /// expression for an application that has it.
  EvaluationContextExtension extension(String id) {
    for (final extension in extensions) {
      if (extension.extensionId == id) {
        return extension;
      }
    }
    final ids = [for (final extension in extensions) extension.extensionId];
    throw StateError(
      'A compiled expression uses the EvaluationContextExtension "$id", '
      'which is not given to what evaluates it (its extensions: '
      '${ids.isEmpty ? 'none' : ids.join(', ')}). The build compiled it for '
      'an application with that extension: keep its bean in the context, '
      'or pass the extension to the API that evaluates the expression.',
    );
  }
}

/// The Dart function the build wrote for one expression.
typedef CompiledExpressionFunction = Object? Function(SpelInput input);

/// One SpEL expression of an annotation that the build compiled: the
/// [attribute] of an [annotation] whose text is [expression].
///
/// The generated `MethodSignature` of a member lists those of its
/// annotations (`MethodSignature.expressions`); the advice finds its own
/// with `MethodSignature.compiledExpression` and calls [evaluate] instead
/// of interpreting [expression].
///
/// The compiled function does what the interpreter does under a default
/// evaluation context, with the same values. When it throws, the advice
/// evaluates the expression again with the interpreter, whose error (type
/// and message) is the one the caller sees: as in Spring's mixed compiler
/// mode, what the expression called before the failure runs again then.
/// The build compiles only expressions the interpreter's default operation
/// limit can never refuse, so an advice whose parser has a lower limit
/// interprets them all
/// ([SpelParserConfiguration.allowsCompiledExpressions]).
///
/// ```dart
/// final compiled = signature.compiledExpression(Cacheable, 'key', text);
/// final key = compiled == null || !configuration.allowsCompiledExpressions
///     ? interpret(text)
///     : compiled.evaluate(SpelInput(args, root: root));
/// ```
final class CompiledExpression {
  /// The compiled [expression] of [annotation]'s [attribute].
  const CompiledExpression(
    this.annotation,
    this.attribute,
    this.expression,
    this.evaluate,
  );

  /// The annotation class whose field holds the expression.
  final Type annotation;

  /// The field's name.
  final String attribute;

  /// The text of the expression (one `#{...}` part of a template).
  final String expression;

  /// The compiled expression.
  final CompiledExpressionFunction evaluate;

  /// The compiled expression of [annotation]'s [attribute] with the text
  /// [expression] among [expressions], or `null` when the build compiled
  /// none.
  static CompiledExpression? find(
    List<CompiledExpression> expressions,
    Type annotation,
    String attribute,
    String expression,
  ) {
    for (final compiled in expressions) {
      if (compiled.annotation == annotation &&
          compiled.attribute == attribute &&
          compiled.expression == expression) {
        return compiled;
      }
    }
    return null;
  }

  @override
  String toString() => '$annotation.$attribute: $expression';
}
