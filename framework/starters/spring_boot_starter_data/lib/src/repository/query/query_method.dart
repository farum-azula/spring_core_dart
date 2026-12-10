import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/annotations.dart';
import 'package:spring_boot_starter_data/src/repository/query/evaluation_context_extension.dart';

/// How the result of a `@Query` method is shaped.
///
/// Spring (Java): the `QueryMethod` result types (`isCollectionQuery()`,
/// `isPageQuery()`, `isSliceQuery()`, `isStreamQuery()`).
enum QueryShape {
  /// A `List` (or an `Iterable`) of the rows.
  list,

  /// A `Set` of the rows.
  set,

  /// A `Page`: a window of the rows and the total.
  page,

  /// A `Slice`: a window of the rows and whether another follows.
  slice,

  /// A `Stream`: the rows as the database sends them.
  stream,

  /// One row (or the one value an extractor returns).
  single,
}

/// What a `@Modifying` method returns.
enum QueryChange {
  /// The number of rows changed (`Future<int>`).
  rows,

  /// Whether any row changed (`Future<bool>`).
  any,

  /// Nothing (`Future<void>`).
  nothing,
}

/// What a compiled `:#{...}` expression of a `@Query` (or of a store's own
/// query) may use besides the method's arguments: the beans (`@clock`),
/// the environment (`@environment.getProperty('x')`), the table of the
/// entity (`#entityName`), the method's name (`#methodName`) and the
/// [extensions] (`principal`, `hasRole('ADMIN')` with Spring Security).
///
/// Spring (Java): the `EvaluationContext` of
/// `org.springframework.data.spel.EvaluationContextProvider`.
final class QueryExpressionContext {
  /// A context over [beanFactory], [environment] and [extensions] for the
  /// method [methodName] of the entity stored in [entityName].
  const QueryExpressionContext({
    required this.entityName,
    required this.methodName,
    this.beanFactory,
    this.environment,
    this.extensions = const [],
  });

  /// The table of the repository's entity: `#entityName`; quoted for a
  /// `@Query`, as the store names it for a store's own query.
  final String entityName;

  /// The name of the method: `#methodName`.
  final String methodName;

  /// The beans, or `null` when the repository has no bean factory.
  final BeanFactory? beanFactory;

  /// The configuration, or `null` when the repository has none.
  final Environment? environment;

  /// What the expressions read besides the arguments: the bare names each
  /// extension gives (Spring Security's `principal`), and the extension
  /// itself by its id (`security.principal`).
  final List<EvaluationContextExtension> extensions;

  /// The bean called [name]: `@name`. Throws an
  /// `ArgumentError` when there is no bean factory.
  Object bean(String name) =>
      (beanFactory ??
              (throw ArgumentError(
                'no BeanFactory to look up the bean @$name',
              )))
          .getBeanByName(name);

  /// The extension of [extensions] whose id is [id], which a compiled
  /// expression reaches the members of its root object through, at each
  /// call: `principal` is the `principal` of the `rootObject` of
  /// `context.extension('security')`.
  ///
  /// Throws a [StateError] when there is none: the build compiled the
  /// expression for an application that has it, and the repository was
  /// created without it.
  EvaluationContextExtension extension(String id) {
    for (final extension in extensions) {
      if (extension.extensionId == id) {
        return extension;
      }
    }
    final ids = [for (final extension in extensions) extension.extensionId];
    throw StateError(
      'An expression of $methodName uses the EvaluationContextExtension '
      '"$id", which the repository does not have (its extensions: '
      '${ids.isEmpty ? 'none' : ids.join(', ')}). The build compiled it for '
      'an application with that extension: leave its bean in the context, '
      'or pass it to the RepositoryFactory.',
    );
  }

  /// What the SpEL interpreter evaluates an expression of the method in,
  /// for one call with [arguments]: they are its root, and each is `#p0`,
  /// `#a0` and `#name` by its place among [parameters]; `#entityName`,
  /// `#methodName`, the beans (`@name`), the environment and the
  /// [extensions] are as a compiled expression has them, and [introspector]
  /// reads the properties and calls the methods of what they give.
  EvaluationContext evaluationContext(
    List<Object?> arguments, {
    required List<String> parameters,
    required Introspector introspector,
  }) {
    final context = StandardEvaluationContext(arguments)
      ..addPropertyAccessor(const EnvironmentAccessor())
      ..addPropertyAccessor(IntrospectionPropertyAccessor(introspector))
      ..addMethodResolver(const EnvironmentMethodResolver())
      ..addMethodResolver(IntrospectionMethodResolver(introspector));
    applyEvaluationContextExtensions(context, extensions);
    if (beanFactory case final factory?) {
      context.beanResolver = BeanFactoryResolver(factory);
    }
    for (var i = 0; i < arguments.length; i++) {
      context
        ..setVariable('p$i', arguments[i])
        ..setVariable('a$i', arguments[i]);
      if (i < parameters.length) {
        context.setVariable(parameters[i], arguments[i]);
      }
    }
    return context
      ..setVariable('entityName', entityName)
      ..setVariable('methodName', methodName);
  }
}

/// A `:#{...}` expression compiled by the build: the value to bind, from
/// the method's [arguments] (in the order of its parameters) and the
/// [context].
///
/// Spring (Java): none; Spring evaluates the SpEL text of a `:#{...}` at
/// each call.
typedef QueryExpression = Object? Function(
  List<Object?> arguments,
  QueryExpressionContext context,
);

/// What the run time needs to know of a `@Query` method once the build has
/// checked it: its annotation, its parameters, the shape of its result.
///
/// The build writes one for each `@Query` method of a repository and hands
/// them to `RepositoryFactory.operations`; it has already refused every
/// mistake it can find in the method and the SQL (an unknown `:name`, a
/// `Page` without a `Pageable`, a misspelled table...), so what is left is
/// what depends on the run time: the `${property}` placeholders, the
/// `{Entity}` placeholders (the mapping names the table and the columns),
/// the expressions, the dialect, and what the database holds.
///
/// ```dart
/// // For: @Query('select title from books where year = :year')
/// //      Future<List<BookCard>> cards(int year);
/// static const _cards = QueryMethod(
///   r'cards',
///   Query(r'select title from books where year = :year'),
///   parameters: [r'year'],
///   element: ClassType<BookCard>(),
/// );
/// ```
///
/// Spring (Java): `org.springframework.data.repository.query.QueryMethod`.
final class QueryMethod {
  /// The method [name] annotated with [query].
  ///
  /// [parameters] are the names of all its parameters, in order; the ones
  /// at [pageable] and [sort] are not bound, the others are, by name.
  /// [shape] is the shape of the result and [element] the type of what one
  /// row becomes (the type itself for a single result); a method that
  /// changes data has a [change] instead of an [element].
  ///
  /// [entities] are the entities the `{Entity}` placeholders name, by
  /// class name. [expressions] has one entry for each `:#{...}` of the SQL
  /// and then of the count query, in text order: the expression compiled
  /// by the build, or `null` to evaluate its text with the SpEL
  /// interpreter. An empty list means every expression is interpreted.
  const QueryMethod(
    this.name,
    this.query, {
    this.parameters = const [],
    this.pageable,
    this.sort,
    this.shape = QueryShape.list,
    this.element,
    this.change,
    this.entities = const {},
    this.expressions = const [],
  }) : assert(
         element != null || change != null,
         'a method reads (element) or changes (change)',
       );

  /// The name of the method.
  final String name;

  /// The annotation: the SQL, the count query, the row mapper or result
  /// set extractor.
  final Query query;

  /// The names of the parameters, in order.
  final List<String> parameters;

  /// The index of the `Pageable` parameter, or null.
  final int? pageable;

  /// The index of the `Sort` parameter, or null.
  final int? sort;

  /// The shape of the result.
  final QueryShape shape;

  /// The type of what one row becomes; null for a method that changes
  /// data.
  final TypeInfo<Object?>? element;

  /// What the method returns when it changes data (`@Modifying`); null for
  /// a method that reads.
  final QueryChange? change;

  /// The entities `{Entity}` placeholders name, by class name.
  final Map<String, Type> entities;

  /// The compiled `:#{...}` expressions, `null` where the text is
  /// interpreted.
  final List<QueryExpression?> expressions;

  /// The parameters bound by name, with their position: all but the
  /// `Pageable` and the `Sort`.
  Map<String, int> get boundParameters => {
    for (final (index, name) in parameters.indexed)
      if (index != pageable && index != sort) name: index,
  };

  @override
  String toString() => 'QueryMethod($name)';
}
