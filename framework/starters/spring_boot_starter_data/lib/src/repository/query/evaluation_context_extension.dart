import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Gives the SpEL of repository queries (the `:#{...}` of a `@Query`, or of
/// a store's own query such as `@PostgrestQuery`) names of its own: the
/// [properties] a bare `name` reads, the [functions] a bare `name(...)`
/// calls, and a [rootObject] whose properties and methods are both.
///
/// Every bean of this type is applied to the queries of every repository.
/// Spring Security's `SecurityEvaluationContextExtension` is one: with
/// `spring_security_core` in the application, a query reads the current
/// user (`:#{principal}`, `:#{authentication?.name}`,
/// `:#{hasRole('ADMIN')}`).
///
/// ```dart
/// // Every query may read the time of the call: `:#{now}`.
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
/// for in the extensions before the method's arguments, the root of the
/// expression: the first extension, in the order of the beans (`@Order`),
/// whose [properties], [functions] or root object has it gives it. Its
/// [extensionId] reaches one extension alone: `time.now`.
///
/// The build compiles the expressions that use the extensions it knows
/// (Spring Security's); an expression that uses one of the application's
/// is interpreted at each call.
///
/// Spring (Java):
/// `org.springframework.data.spel.spi.EvaluationContextExtension`.
abstract class EvaluationContextExtension {
  /// An extension.
  const EvaluationContextExtension();

  /// The name an expression reaches this extension alone by:
  /// `security.principal` is the `principal` of Spring Security's
  /// extension, whatever another extension has.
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

/// Applies [extensions] to [context], made for one evaluation of an
/// expression whose root is the method's arguments: a bare name, and an
/// extension's id, is looked for in them before anything else, then each
/// extension [EvaluationContextExtension.customize]s the context.
///
/// Spring (Java): `ExtensionAwareEvaluationContextProvider`.
void applyEvaluationContextExtensions(
  StandardEvaluationContext context,
  List<EvaluationContextExtension> extensions,
) {
  if (extensions.isEmpty) {
    return;
  }
  final members = _ExtensionMembers([
    for (final extension in extensions) _Extension(extension),
  ]);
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
// reached by its id.
//
// Spring (Java): `ExtensionAwareEvaluationContextProvider`'s
// `ExtensionAwarePropertyAccessor`, which is also the method resolver.
// Spring's answers for a property of any value; this one for the root
// only, so `#book.name` stays the book's.
final class _ExtensionMembers implements PropertyAccessor, MethodResolver {
  _ExtensionMembers(this.extensions);

  final List<_Extension> extensions;

  // The extensions a name of [target] is looked for in.
  Iterable<_Extension> _scope(EvaluationContext context, Object target) =>
      switch (target) {
        _Extension() => [target],
        _ when identical(target, context.rootObject) => extensions,
        _ => const [],
      };

  // What reads the property [name] of [target], or null.
  Object? Function()? _property(
    EvaluationContext context,
    Object target,
    String name,
  ) {
    if (identical(target, context.rootObject)) {
      for (final extension in extensions) {
        if (extension.extension.extensionId == name) {
          return () => extension;
        }
      }
    }
    for (final extension in _scope(context, target)) {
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
    }
    return null;
  }

  @override
  bool canRead(EvaluationContext context, Object target, String name) =>
      _property(context, target, name) != null;

  @override
  Object? read(EvaluationContext context, Object target, String name) =>
      _property(context, target, name)!();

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
    for (final extension in _scope(context, target)) {
      final function = extension.functions[name];
      if (function != null &&
          VarargsFunction.accepts(function, arguments.length)) {
        return (context, _, args) => VarargsFunction.apply(
          function,
          VarargsFunction.convertArguments(
            function,
            args,
            context.typeConverter,
          ),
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
    }
    return null;
  }
}
