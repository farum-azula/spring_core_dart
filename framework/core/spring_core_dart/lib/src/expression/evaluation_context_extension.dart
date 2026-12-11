import 'dart:collection';

import 'package:spring_core_dart/src/beans/introspection.dart';
import 'package:spring_core_dart/src/beans/object_provider.dart';
import 'package:spring_core_dart/src/expression/compiled_expression.dart';
import 'package:spring_core_dart/src/expression/evaluation_context.dart';
import 'package:spring_core_dart/src/expression/extension_lookup.dart';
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
/// // Every expression may read the time of the call: `now`. The build
/// // reads the names from the literals: no declaration is needed.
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
/// for in the extensions before the root of the expression, as Spring Data
/// looks for it:
///
/// - an extension's [extensionId] first: a bare `time` is the extension
///   itself, whatever property another extension gives, and `time.now`
///   reads the extension's own `now`;
/// - then the extensions in their order reversed: sorted by their order
///   (`PriorityOrdered`, `Ordered`, `@Order`; the others last, in the
///   order of their beans), the last one is asked first, so of two
///   extensions that give a name, the one sorted later answers it. Within
///   an extension, [properties] hide the members of [rootObject], and
///   [functions] its methods. A function is answered by the first
///   extension asked that has one taking the call's arguments.
///
/// Two extensions of one id fail every lookup with a [StateError]
/// (Spring's `Duplicate key`), as their evaluation context cannot be made.
/// In method security expressions an extension may not give a name of
/// Spring Security's (`hasRole`, `principal`, ...): the build or the start
/// fails instead.
///
/// The build compiles every expression it can; it reads the names of an
/// extension from its code (the literal of [extensionId], the literal keys
/// of [properties] and [functions], the declared type of [rootObject]),
/// and from its `@SpelContributes` what the code cannot show (keys read
/// from the configuration). A name of the extensions
/// the build knows is compiled with a check, at each call, that the lookup
/// above answers it with that extension; when another one may answer, the
/// expression is interpreted, which looks the name up as described. An
/// expression that uses a name of the application's own extensions is
/// interpreted at each call.
///
/// Spring (Java):
/// `org.springframework.data.spel.spi.EvaluationContextExtension`.
abstract class EvaluationContextExtension {
  /// An extension.
  const EvaluationContextExtension();

  /// The name an expression reaches this extension alone by:
  /// `security.principal` is the `principal` of Spring Security's
  /// extension, whatever another extension has. A bare name that is an
  /// extension's id is the extension, before any property of that name,
  /// its own too: an extension `tenant` that gives `tenant` makes a bare
  /// `tenant` the extension, as in Spring. Two extensions of one id fail
  /// every lookup.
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
/// of the expression is looked for in them before the root object, as
/// Spring Data looks for it (an extension's id first, then the extensions
/// in their order reversed; see [EvaluationContextExtension]), then each
/// extension [EvaluationContextExtension.customize]s the context. The
/// extensions are sorted by `PriorityOrdered` and `Ordered`, each keeping
/// its place among equals: a list of beans comes in the container's order,
/// which follows `@Order` too. Two extensions of one id fail every lookup
/// with a [StateError]; an expression that reads no bare name never looks.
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
  final members = _ExtensionMembers(extensions, rootNames);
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
// reached by its id, looked up as Spring Data looks them up.
//
// Spring (Java): `ExtensionAwareEvaluationContextProvider`'s
// `ExtensionAwarePropertyAccessor`, which is also the method resolver.
// Spring's answers for a property of any value; this one answers for the
// root only, so `#book.name` stays the book's.
final class _ExtensionMembers implements PropertyAccessor, MethodResolver {
  _ExtensionMembers(this._extensions, this.rootNames);

  final List<EvaluationContextExtension> _extensions;

  final Set<String> rootNames;

  // Made at the first bare name: its ids and order, which fail when two
  // extensions share an id.
  ExtensionLookup get _lookup => ExtensionLookup.of(_extensions);

  // The extensions of this evaluation, each asked once for what it gives.
  final _evaluated = Map<EvaluationContextExtension, _Extension>.identity();

  _Extension _of(EvaluationContextExtension extension) =>
      _evaluated[extension] ??= _Extension(extension);

  // Whether [name] of [target] is a bare name of the expression: one of
  // its root that the extensions are asked for.
  bool _bare(EvaluationContext context, Object target, String name) =>
      identical(target, context.rootObject) && !rootNames.contains(name);

  // The extension whose id is [name], as the value it reads.
  _Extension? _withId(String name) => switch (_lookup.withId(name)) {
    final extension? => _of(extension),
    null => null,
  };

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

  // What reads the property [name] in the first extension asked that has
  // it; null when none has it.
  Object? Function()? _firstProperty(EvaluationContext context, String name) {
    for (final extension in _lookup.askedInOrder) {
      if (_propertyOf(context, _of(extension), name) case final read?) {
        return read;
      }
    }
    return null;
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

  // Spring answers a property of an extension reached by its id when any
  // extension has a name of it (an id, a property), with what this one
  // gives, null when it gives none of that name.
  @override
  bool canRead(EvaluationContext context, Object target, String name) {
    if (target is _Extension) {
      return _lookup.isId(name) || _firstProperty(context, name) != null;
    }
    if (!_bare(context, target, name)) {
      return false;
    }
    return _lookup.isId(name) || _firstProperty(context, name) != null;
  }

  @override
  Object? read(EvaluationContext context, Object target, String name) {
    if (target is _Extension) {
      return _propertyOf(context, target, name)?.call();
    }
    if (_withId(name) case final extension?) {
      return extension;
    }
    return _firstProperty(context, name)?.call();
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
    if (target is _Extension) {
      return _methodOf(context, target, name, arguments);
    }
    if (!_bare(context, target, name)) {
      return null;
    }
    for (final extension in _lookup.askedInOrder) {
      if (_methodOf(context, _of(extension), name, arguments) case final run?) {
        return run;
      }
    }
    return null;
  }
}

/// Checks that [extension] gives every name its `@SpelContributes`
/// ([declared]) says, and returns it: each of the declared `names` is its
/// [EvaluationContextExtension.extensionId], one of its properties or
/// functions, or a property or method of its root object (as
/// [introspector] describes it, or a property an accessor its `customize`
/// adds reads); each of the `variables` one of its functions or a variable
/// its `customize` sets. The members it declares on other classes are not
/// checked: no instance is at hand.
///
/// The generated bean definition of an extension class that carries the
/// annotation creates the bean through it, so a declaration that promises
/// a name the extension does not give stops the start.
///
/// Throws a [StateError] naming every missing name.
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
  if (missing.isNotEmpty) {
    throw StateError(
      'The EvaluationContextExtension "${extension.extensionId}" '
      '(${extension.runtimeType}) declares with @SpelContributes names it '
      'does not give: ${missing.join(', ')}. Give them (its id, a property, '
      'a function, a member of its @Introspected root object), or take them '
      'out of the declaration.',
    );
  }
  return extension;
}
