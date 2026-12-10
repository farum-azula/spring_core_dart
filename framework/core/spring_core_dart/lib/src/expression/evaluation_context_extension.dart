import 'dart:collection';

import 'package:spring_core_dart/src/beans/introspection.dart';
import 'package:spring_core_dart/src/beans/object_provider.dart';
import 'package:spring_core_dart/src/expression/compiled_expression.dart';
import 'package:spring_core_dart/src/expression/evaluation_context.dart';
import 'package:spring_core_dart/src/expression/expression.dart';
import 'package:spring_core_dart/src/expression/expression_exceptions.dart';
import 'package:spring_core_dart/src/expression/introspection_access.dart';
import 'package:spring_core_dart/src/expression/root_names.dart';
import 'package:spring_core_dart/src/expression/spel_parser.dart';
import 'package:spring_core_dart/src/expression/spel_type.dart';

/// Gives the SpEL of the framework names of its own: the [properties] a
/// bare `name` reads, the [functions] a bare `name(...)` calls, a
/// [rootObject] whose properties and methods are both, and whatever
/// [customize] adds to the context (property accessors for the members of
/// another class, variables).
///
/// It is the one place names are added to expressions, wherever they are
/// evaluated: the keys and conditions of the cache annotations, the
/// method security annotations, the `#{...}` of the Supabase interfaces,
/// the `:#{...}` of repository queries and the rate limit keys. Every bean
/// of this type is applied. Spring Security's
/// `SecurityEvaluationContextExtension` is one: a query or a cache key
/// reads the current user (`:#{principal}`, `:#{authentication?.name}`,
/// `:#{hasRole('ADMIN')}`).
///
/// ```dart
/// // Every expression may read the time of the call: `now`.
/// @SpelContributes(names: {'now'})
/// @Component()
/// class TimeExtension extends EvaluationContextExtension {
///   @override
///   String get extensionId => 'time';
///
///   @override
///   Map<String, Object?> get properties => {'now': DateTime.now().toUtc()};
/// }
///
/// // @Query('select * from tasks where due < :#{now}')
/// // Future<List<Task>> findOverdue();
/// ```
///
/// A bare name of an expression (`now`, `hasRole('ADMIN')`, `#root.now`;
/// not a property of another value: `#task.now` is the task's) is looked
/// for in the extensions before the root of the expression: the extension
/// whose [properties], [functions] or root object has it, or whose
/// [extensionId] it is, gives it. A name two extensions have is refused,
/// whatever the order of their beans: the build refuses the expression
/// when it knows both extensions, the start when it reads them (the
/// queries of the repositories), the evaluation in any case. The
/// expression names the extension it means by its id instead, which
/// reaches one extension alone: `time.now`. So is a name that is both an
/// extension's id and a property it gives (an extension `tenant` with a
/// property `tenant`): give the extension another id. In method security
/// expressions an extension may not give a name of Spring Security's
/// (`hasRole`, `principal`, ...): the build or the start fails instead.
///
/// The build compiles every expression it can; the names of an extension
/// are known to it from the extension's `@SpelContributes`, or, without
/// one, from the declared type of [rootObject]. An expression that uses a
/// name of an extension is interpreted at each call.
///
/// Spring (Java):
/// `org.springframework.data.spel.spi.EvaluationContextExtension`.
abstract class EvaluationContextExtension {
  /// An extension.
  const EvaluationContextExtension();

  /// The name an expression reaches this extension alone by:
  /// `security.principal` is the `principal` of Spring Security's
  /// extension, whatever another extension has. It is none of the names
  /// the extension gives as properties: a bare read of such a name could
  /// mean either, and is refused (Spring reads the extension).
  ///
  /// Spring (Java): `getExtensionId()`, of `ExtensionIdAware`.
  String get extensionId;

  /// The values bare names read, asked once for each evaluation; a
  /// property hides a member of [rootObject] of the same name. None by
  /// default.
  ///
  /// Spring (Java): `getProperties()`.
  Map<String, Object?> get properties => const {};

  /// The functions bare `name(...)` calls run with the expression's
  /// arguments, asked once for each evaluation: each a Dart `Function` or a
  /// `VarargsFunction`, as `StandardEvaluationContext.registerFunction`
  /// takes them. A function hides a method of [rootObject] of the same
  /// name. None by default.
  ///
  /// Spring (Java): `getFunctions()`.
  Map<String, Object> get functions => const {};

  /// The object whose properties and methods are bare names of an
  /// expression (`principal`, `hasRole('ADMIN')`), asked once for each
  /// evaluation; `null` (the default) for none. Its members are read
  /// through the evaluation context: as an `@Introspected` class, or by
  /// what [customize] adds.
  ///
  /// Spring (Java): `getRootObject()`.
  Object? get rootObject => null;

  /// Adds to [context], made for one evaluation, what reads the members of
  /// [rootObject] and of the values an expression reaches through it
  /// (property accessors, method resolvers), as Dart has no reflection.
  /// Nothing by default.
  ///
  /// Spring (Java): none; Spring reads them by reflection.
  void customize(StandardEvaluationContext context) {}
}

/// The `EvaluationContextExtension` beans [provider] gives, in their order,
/// asked for the first time the list is read: at the first evaluation.
///
/// What evaluates expressions is often made early: an advice (the cache
/// interceptor, method security), a filter. Taking the extensions through
/// this list, it does not create them, and the beans they depend on, with
/// itself: a bean an extension needs is then made later, wrapped by every
/// advice it has.
///
/// ```dart
/// create: (r) => CacheInterceptor(
///   extensions: lazyEvaluationContextExtensions(
///     r.provider<EvaluationContextExtension>(),
///   ),
/// ),
/// ```
List<EvaluationContextExtension> lazyEvaluationContextExtensions(
  ObjectProvider<EvaluationContextExtension> provider,
) => _LazyExtensions(provider);

final class _LazyExtensions extends ListBase<EvaluationContextExtension> {
  _LazyExtensions(this._provider);

  final ObjectProvider<EvaluationContextExtension> _provider;

  late final List<EvaluationContextExtension> _extensions = List.unmodifiable(
    _provider.orderedList(),
  );

  @override
  int get length => _extensions.length;

  @override
  set length(int length) => _extensions.length = length;

  @override
  EvaluationContextExtension operator [](int index) => _extensions[index];

  @override
  void operator []=(int index, EvaluationContextExtension value) =>
      _extensions[index] = value;
}

/// Applies [extensions] to [context], made for one evaluation: a bare name
/// of the expression, and an extension's id, is looked for in them before
/// the root object, then each extension
/// [EvaluationContextExtension.customize]s the context. A bare name two
/// extensions give fails the evaluation (an `AccessException` naming them
/// is the cause of the `SpelEvaluationException`): the expression names
/// the one it means by its id.
///
/// [rootNames] are names of the root object that keep their meaning
/// whatever the extensions give: they are never looked for in the
/// extensions. A place whose root names are refused to the extensions
/// (method security) needs none; one where an extension may give them for
/// other expressions (the request's `principal` of a rate limit key, while
/// Spring Security's extension gives its own) passes them.
///
/// ```dart
/// final context = StandardEvaluationContext(root);
/// applyEvaluationContextExtensions(context, extensions);
/// ```
///
/// Spring (Java): `ExtensionAwareEvaluationContextProvider`.
void applyEvaluationContextExtensions(
  StandardEvaluationContext context,
  List<EvaluationContextExtension> extensions, {
  Set<String> rootNames = const {},
}) {
  if (extensions.isEmpty) {
    return;
  }
  final members = _ExtensionMembers([
    for (final extension in extensions) _Extension(extension),
  ], rootNames);
  context
    ..propertyAccessors.insert(0, members)
    ..methodResolvers.insert(0, members);
  for (final extension in extensions) {
    extension.customize(context);
  }
}

// One extension in one evaluation: what it gives is asked once. It is also
// the value of the extension's id, whose members are the extension's alone
// (`security.principal`).
final class _Extension {
  _Extension(this.extension);

  final EvaluationContextExtension extension;

  late final Map<String, Object?> properties = extension.properties;
  late final Map<String, Object> functions = extension.functions;
  late final Object? root = extension.rootObject;

  @override
  String toString() => 'EvaluationContextExtension(${extension.extensionId})';
}

// The bare names of an expression (members of its root, the method's
// arguments) that the extensions give, and the members of an extension
// reached by its id. A bare name two extensions give is refused: which
// one an expression reads must not depend on the order of the beans.
//
// Spring (Java): `ExtensionAwareEvaluationContextProvider`'s
// `ExtensionAwarePropertyAccessor`, which is also the method resolver.
// Spring's answers for a property of any value, the first extension that
// has a name giving it; this one answers for the root only, so
// `#book.name` stays the book's, and refuses a name two extensions give.
final class _ExtensionMembers implements PropertyAccessor, MethodResolver {
  _ExtensionMembers(this.extensions, this.rootNames);

  final List<_Extension> extensions;

  final Set<String> rootNames;

  // Whether [name] of [target] is a bare name of the expression: one of
  // its root that the extensions are asked for.
  bool _bare(EvaluationContext context, Object target, String name) =>
      identical(target, context.rootObject) && !rootNames.contains(name);

  // What reads the property [name] of [target] in each extension that
  // gives it: the extension itself when [name] is its id, and its property
  // too when it also gives one of that name (two meanings, refused).
  List<(_Extension, Object? Function())> _properties(
    EvaluationContext context,
    Object target,
    String name,
  ) {
    if (target is _Extension) {
      return [
        if (_propertyOf(context, target, name) case final read?) (target, read),
      ];
    }
    if (!_bare(context, target, name)) {
      return const [];
    }
    return [
      for (final extension in extensions) ...[
        if (extension.extension.extensionId == name)
          (extension, () => extension),
        if (_propertyOf(context, extension, name) case final read?)
          (extension, read),
      ],
    ];
  }

  // What reads the property [name] of [extension]: one of its properties,
  // or a property of its root object; null when it has none.
  Object? Function()? _propertyOf(
    EvaluationContext context,
    _Extension extension,
    String name,
  ) {
    final properties = extension.properties;
    if (properties.containsKey(name)) {
      return () => properties[name];
    }
    if (extension.root case final root?) {
      for (final accessor in context.propertyAccessors) {
        if (!identical(accessor, this) &&
            accessor.canRead(context, root, name)) {
          return () => accessor.read(context, root, name);
        }
      }
    }
    return null;
  }

  // What runs the method [name] of [target] with [arguments] in each
  // extension that gives it.
  List<(_Extension, MethodExecutor)> _methods(
    EvaluationContext context,
    Object target,
    String name,
    List<Object?> arguments,
  ) {
    final scope = switch (target) {
      _Extension() => [target],
      _ when _bare(context, target, name) => extensions,
      _ => const <_Extension>[],
    };
    return [
      for (final extension in scope)
        if (_methodOf(context, extension, name, arguments) case final run?)
          (extension, run),
    ];
  }

  // What runs the method [name] of [extension] with [arguments]: one of
  // its functions, or a method of its root object; null when it has none.
  MethodExecutor? _methodOf(
    EvaluationContext context,
    _Extension extension,
    String name,
    List<Object?> arguments,
  ) {
    final function = extension.functions[name];
    if (function != null &&
        VarargsFunction.accepts(function, arguments.length)) {
      return (context, _, args) => VarargsFunction.apply(
        function,
        VarargsFunction.convertArguments(function, args, context.typeConverter),
      );
    }
    if (extension.root case final root?) {
      for (final resolver in context.methodResolvers) {
        if (identical(resolver, this)) {
          continue;
        }
        if (resolver.resolve(context, root, name, arguments)
            case final executor?) {
          return (context, _, args) => executor(context, root, args);
        }
      }
    }
    return null;
  }

  @override
  bool canRead(EvaluationContext context, Object target, String name) =>
      _properties(context, target, name).isNotEmpty;

  @override
  Object? read(EvaluationContext context, Object target, String name) {
    final found = _properties(context, target, name);
    if (found.length > 1) {
      throw AccessException(
        _ambiguity(name, [for (final (extension, _) in found) extension]),
      );
    }
    return found.single.$2();
  }

  @override
  bool canWrite(EvaluationContext context, Object target, String name) => false;

  @override
  void write(
    EvaluationContext context,
    Object target,
    String name,
    Object? newValue,
  ) => throw UnsupportedError('An extension cannot assign $name');

  @override
  MethodExecutor? resolve(
    EvaluationContext context,
    Object target,
    String name,
    List<Object?> arguments,
  ) {
    final found = _methods(context, target, name, arguments);
    if (found.length > 1) {
      final problem = _ambiguity(name, [
        for (final (extension, _) in found) extension,
      ], method: true);
      return (_, _, _) => throw AccessException(problem);
    }
    return found.firstOrNull?.$2;
  }
}

// The problem of the bare name [name] that each of [givers] gives (an
// extension twice when it is its id and a property it gives).
String _ambiguity(String name, List<_Extension> givers, {bool method = false}) {
  final distinct = {...givers}.toList();
  if (distinct.length == 1) {
    return "'$name' is the id of the EvaluationContextExtension '$name' and "
        'a property it gives: a bare $name could mean either. Give the '
        'extension another id';
  }
  final ids = [for (final giver in distinct) giver.extension.extensionId];
  final shown = [
    for (final id in ids)
      if (id == name) "'$id' (its id)" else "'$id'",
  ];
  final qualified = [
    for (final id in ids)
      if (id != name) '$id.$name${method ? '(...)' : ''}',
  ];
  final renamed = ids.contains(name)
      ? ", or give the extension '$name' another id"
      : '';
  return "'$name' is given by more than one EvaluationContextExtension: "
      '${shown.sublist(0, shown.length - 1).join(', ')} and ${shown.last}. '
      'Name the one the expression means by its id'
      '${qualified.isEmpty ? '' : ' (${qualified.join(' or ')})'}$renamed';
}

/// The problems of the bare names of [expression] that two or more of
/// [extensions] give: each a name of the expression's root (`principal`,
/// `hasRole('ADMIN')`, `#root.principal`) that its evaluation would refuse,
/// as which extension's it is cannot be told, or a name that is both an
/// extension's id and a property it gives. A name the expression reads
/// through an extension's id (`security.principal`) is no problem, nor is
/// one of [rootNames] (as [applyEvaluationContextExtensions] takes them).
///
/// Nothing of the expression runs, but the extensions are asked what they
/// give as an evaluation asks them (their properties, functions and root
/// objects, read through what their `customize` adds and through
/// [introspector]): call it where an evaluation could run, once the
/// application has started. The data starter checks the expressions of
/// the repositories' queries so at the end of the start. An expression
/// that is not valid SpEL has no problem here: its parse reports it.
///
/// ```dart
/// ambiguousExtensionNames(
///   'owner = principal.username',
///   [tenantExtension, securityExtension],
/// ); // ["'principal' is given by more than one ... (tenant.principal or
///    //  security.principal)"]
/// ```
List<String> ambiguousExtensionNames(
  String expression,
  List<EvaluationContextExtension> extensions, {
  Introspector? introspector,
  Set<String> rootNames = const {},
}) {
  if (extensions.isEmpty) {
    return const [];
  }
  final SpelExpression parsed;
  try {
    parsed = SpelExpressionParser().parseRaw(expression);
  } on ParseException {
    return const [];
  }
  final names = spelRootNames(parsed.ast);
  if (names.isEmpty) {
    return const [];
  }
  final described = introspector ?? Introspector.shared;
  final root = Object();
  final context = StandardEvaluationContext(root)
    ..addPropertyAccessor(IntrospectionPropertyAccessor(described))
    ..addMethodResolver(IntrospectionMethodResolver(described));
  applyEvaluationContextExtensions(context, extensions, rootNames: rootNames);
  final resolver = context.propertyAccessors
      .whereType<_ExtensionMembers>()
      .first;
  final problems = <String>{};
  for (final name in names) {
    final givers = name.arguments == null
        ? [
            for (final (extension, _) in resolver._properties(
              context,
              root,
              name.name,
            ))
              extension,
          ]
        : [
            for (final (extension, _) in resolver._methods(
              context,
              root,
              name.name,
              List<Object?>.filled(name.arguments!, null),
            ))
              extension,
          ];
    if (givers.length > 1) {
      problems.add(_ambiguity(name.name, givers, method: name.isMethod));
    }
  }
  return [...problems];
}

/// Checks that [extension] gives every name its `@SpelContributes`
/// ([declared]) says, and returns it: each of the declared `names` is its
/// [EvaluationContextExtension.extensionId], one of its properties or
/// functions, or a property or method of its root object (as
/// [introspector] describes it, or a property an accessor its `customize`
/// adds reads); each of the `variables` one of its functions or a variable
/// its `customize` sets. The members it declares on other classes are not
/// checked: no instance is at hand. Its id must not be a property it gives
/// (of its own or of its root object): a bare read of it could mean
/// either, and is refused.
///
/// The generated bean definition of an extension class that carries the
/// annotation creates the bean through it, so a declaration that promises
/// a name the extension does not give, or an id that is one of its
/// properties, stops the start.
///
/// Throws a [StateError] naming every missing name, and the id that is a
/// property.
///
/// ```dart
/// create: (r) => checkSpelContributions(
///   TimeExtension(),
///   const SpelContributes(names: {'now'}),
/// ),
/// ```
T checkSpelContributions<T extends EvaluationContextExtension>(
  T extension,
  SpelContributes declared, {
  Introspector? introspector,
}) {
  final properties = extension.properties;
  final functions = extension.functions;
  final root = extension.rootObject;
  final introspection = root == null
      ? null
      : (introspector ?? Introspector.shared).findIntrospection(root);
  final context = StandardEvaluationContext(root);
  extension.customize(context);
  // A property of a root object that is not introspected, read through an
  // accessor its customize adds.
  bool accessible(String name) =>
      root != null &&
      context.propertyAccessors.any(
        (accessor) => accessor.canRead(context, root, name),
      );
  final missing = [
    for (final name in declared.names)
      if (name != extension.extensionId &&
          !properties.containsKey(name) &&
          !functions.containsKey(name) &&
          introspection?.getProperty(name) == null &&
          introspection?.getMethod(name) == null &&
          !accessible(name))
        name,
    for (final name in declared.variables)
      if (!functions.containsKey(name) && context.lookupVariable(name) == null)
        '#$name',
  ];
  final id = extension.extensionId;
  final named =
      'The EvaluationContextExtension "$id" (${extension.runtimeType})';
  final undeclared =
      '$named declares with @SpelContributes names it does not give: '
      '${missing.join(', ')}. Give them (its id, a property, a function, a '
      'member of its @Introspected root object), or take them out of the '
      'declaration.';
  final shadowing =
      "$named gives a property named as its id, '$id': a bare $id could "
      'mean either, and the expressions that read it are refused. Give the '
      'extension another id.';
  final problems = [
    if (missing.isNotEmpty) undeclared,
    if (properties.containsKey(id) ||
        introspection?.getProperty(id) != null ||
        accessible(id))
      shadowing,
  ];
  if (problems.isNotEmpty) {
    throw StateError(problems.join(' '));
  }
  return extension;
}
