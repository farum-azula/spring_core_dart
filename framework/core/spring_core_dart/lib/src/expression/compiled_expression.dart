import 'package:spring_core_dart/src/beans/bean_factory.dart';
import 'package:spring_core_dart/src/beans/exceptions.dart';
import 'package:spring_core_dart/src/core/env/property_resolver.dart';
import 'package:spring_core_dart/src/expression/evaluation_context.dart';
import 'package:spring_core_dart/src/expression/evaluation_context_extension.dart';
import 'package:spring_core_dart/src/expression/extension_lookup.dart';
import 'package:spring_core_dart/src/expression/spel_parser_configuration.dart';

/// Declares that a field of an annotation holds SpEL, and what its
/// expressions see, so that the build compiles them to Dart.
///
/// A package or an application puts it on the fields of its own
/// annotations; nothing else is needed on the annotation for the members an
/// aspect or an advisor proxies. For every bean member that carries the
/// annotation, the build compiles the expression with the member's types:
/// `#isbn` becomes the argument as a `String`, a misspelled name or member
/// is a build error with a suggestion, and the generated code calls the
/// compiled function instead of interpreting the text at each call
/// ([CompiledExpression]). What it cannot compile (`T(...)`, selections, a
/// method of a value of type `Object`) stays with the interpreter, which
/// the advice still holds; so does `spring.expression.compiler.mode: off`,
/// which writes no compiled form at all.
///
/// A bare name is a member of the [root] object: with no [root], an
/// expression reads only the arguments and the [variables]. Code that
/// calls the methods itself instead of a proxy (a `BeanPostProcessor`)
/// finds them in `BeanDefinition.annotatedMethods` when the annotation
/// class also carries `@BeanMethodAnnotation()`, and the compiled form of
/// the expressions no proxy evaluates with
/// `IntrospectedMethod.compiledExpression`: those of a bean the build
/// writes no proxy class for, because no pointcut matches it.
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
    this.keepRootNames = false,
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
  /// [rootValues]) is a build error: an extension must not shadow it,
  /// unless [keepRootNames].
  final List<Type> extendedBy;

  /// Whether the names of [root] keep their meaning whatever the
  /// extensions of [extendedBy] give: the advice applies the extensions
  /// with the root's names as `rootNames`
  /// (`applyEvaluationContextExtensions`), so a bare name of the root reads
  /// the root, and an extension that gives it (Spring Security's
  /// `principal`, for the request's `principal` of a rate limit key) is no
  /// build error. `false`: such an extension is refused, as method security
  /// refuses it.
  final bool keepRootNames;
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
/// expressions that its code does not show, on the extension's class: sugar
/// that lets the build check and compile the expressions around them.
///
/// The build reads most names from the extension's code: the literal its
/// `extensionId` returns, the literal keys of the map literals its
/// `properties` and `functions` return (and `rootObject`, when it returns
/// one), and the members the declared type of its `rootObject` shows (those
/// its class lets expressions use). An extension written that way needs no
/// declaration. The declaration is for what the code cannot show: keys read
/// at run time (`properties => _settings`, from the configuration), the
/// variables and member accessors its `customize` adds. It adds those names,
/// and says that the extension gives no others.
///
/// The build leaves to the interpreter every expression that uses one of
/// the extension's names, and keeps compiling the others; a misspelled name
/// is still a build error. Without the declaration, an extension whose
/// `properties` or `functions` are no literals, or that overrides
/// `customize`, may give any name, so every name the build does not know is
/// left to the interpreter instead of being a build error. A declared name
/// that literal code clearly does not give is a build error; at the start,
/// the application checks that the extension really gives the names
/// declared here ([checkSpelContributions]).
///
/// ```dart
/// // The keys come from the configuration: the code cannot show them.
/// @SpelContributes(names: {'region', 'plan'})
/// @Component()
/// class SettingsExtension extends EvaluationContextExtension {
///   SettingsExtension(this._settings);
///
///   final Map<String, Object?> _settings;
///
///   @override
///   String get extensionId => 'settings';
///
///   @override
///   Map<String, Object?> get properties => _settings;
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
  /// members of its root object. Its `extensionId` is one when it is no
  /// literal: it lets an expression name the extension (`tenant.principal`
  /// reads its own `principal`, whatever another extension gives); the
  /// build leaves it to the interpreter, as the other names.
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
    this.properties,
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

  /// Reads a property of a value whose type the build did not know (the
  /// `username` of a `principal` typed `Object`) as the advice's
  /// interpreter reads it: through the property accessors of its
  /// evaluation context ([readingThrough]); `null` when the advice has
  /// none, and a compiled expression that needs one throws.
  final Object? Function(Object target, String name)? properties;

  /// What reads the properties of values through the property accessors
  /// of the evaluation context [context] makes, as the interpreter does:
  /// the first that can read the property reads it. [context] is called at
  /// the first read; the advice gives the same context to the interpreter
  /// when the compiled expression fails, so it is made once per call.
  ///
  /// ```dart
  /// StandardEvaluationContext? made;
  /// StandardEvaluationContext context() => made ??= createContext();
  /// final input = SpelInput(
  ///   args,
  ///   properties: SpelInput.readingThrough(context),
  /// );
  /// ```
  static Object? Function(Object target, String name) readingThrough(
    EvaluationContext Function() context,
  ) => (target, name) {
    final made = context();
    for (final accessor in made.propertyAccessors) {
      if (accessor.canRead(made, target, name)) {
        return accessor.read(made, target, name);
      }
    }
    throw StateError(
      "No property accessor reads '$name' of a ${target.runtimeType}: the "
      'expression is left to the interpreter.',
    );
  };

  /// The property [name] of [target], a value whose type the build did not
  /// know, read by [properties]; `null` for a null [target] when
  /// [nullSafe] (`principal?.username`).
  ///
  /// Throws a [StateError] for a null [target] otherwise, when there is no
  /// [properties], and when nothing reads the property: the advice then
  /// evaluates the expression with the interpreter, whose answer (its
  /// error too) is Spring's.
  Object? property(Object? target, String name, {bool nullSafe = false}) {
    if (target == null) {
      if (nullSafe) {
        return null;
      }
      throw StateError("'$name' of null: left to the interpreter.");
    }
    final read =
        properties ??
        (throw StateError(
          "'$name' of a ${target.runtimeType} needs the advice's property "
          'accessors: left to the interpreter.',
        ));
    return read(target, name);
  }

  /// The bean named [name] of [beans], which a compiled expression names
  /// (`@rooms`); [condition], when the bean is one an auto-configuration
  /// registers only under a condition (as written,
  /// `@ConditionalOnMissingBean(ObjectMapper)`).
  ///
  /// Throws a [StateError] naming the bean when there are no [beans] (what
  /// evaluates the expression was given no bean factory), and a
  /// `NoSuchBeanDefinitionException` naming the bean and its [condition]
  /// when the bean is absent.
  ///
  /// ```dart
  /// // '@rooms.isOpen(#this.room)', compiled:
  /// (input.bean('rooms') as Rooms).isOpen((input.root! as Meeting).room);
  /// ```
  Object bean(String name, {String? condition}) {
    final factory =
        beans ??
        (throw StateError(
          "A compiled expression names the bean '$name', and what evaluates "
          'it has no bean factory to find it in: give it one (a '
          'BeanValidator its beanFactory, an advice the context).',
        ));
    if (condition != null && !factory.containsBean(name)) {
      throw NoSuchBeanDefinitionException.conditional(name, condition);
    }
    return factory.getBeanByName(name);
  }

  /// The extension of [extensions] whose id is [id].
  ///
  /// Throws a [StateError] when there is none (the build compiled the
  /// expression for an application that has it), and when two extensions
  /// have one id, as every lookup of Spring Data fails then.
  EvaluationContextExtension extension(String id) {
    if (ExtensionLookup.of(extensions).withId(id) case final extension?) {
      return extension;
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

  /// The extension of id [id], whose root object a compiled expression
  /// reads [name] of: a property, or a method taking [arguments] arguments
  /// when that is given. [name] is a bare name of the expression
  /// (`authentication`), or, when [qualified], the member of the extension
  /// reached by its id (`security.principal`).
  ///
  /// The build cannot know the beans' order, so the compiled code asks
  /// here whether Spring Data's lookup of [extensions] reads [name] from
  /// that root object: the extensions sorted by their order and asked from
  /// the last, an id before any property, an extension's own properties
  /// and functions before its root's. Throws a [StateError] when it may
  /// read it elsewhere (another extension asked first gives [name] or has a
  /// root object of its own, the extension gives [name] itself, an
  /// extension's id is [name]): the advice then evaluates the expression
  /// with the interpreter, whose answer is Spring's. Throws as [extension]
  /// does when no extension, or more than one, has the id [id].
  EvaluationContextExtension extensionFor(
    String name,
    String id, {
    int? arguments,
    bool qualified = false,
  }) {
    final extension = this.extension(id);
    if (ExtensionLookup.of(extensions).rootOf(
          name,
          id,
          arguments: arguments,
          qualified: qualified,
        ) ==
        null) {
      throw StateError(
        "The lookup of the EvaluationContextExtensions may read '$name' "
        "elsewhere than from the root object of '${extension.extensionId}': "
        'the expression is left to the interpreter.',
      );
    }
    return extension;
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
