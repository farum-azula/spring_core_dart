import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:spring_core_dart_generator/src/data/data_schema.dart';
import 'package:spring_core_dart_generator/src/data/part_tree.dart';
import 'package:spring_core_dart_generator/src/data/part_tree_parser.dart';

/// The query language of a store, for the build's check of the methods
/// annotated with the store's own query annotation (one whose class
/// carries `@QueryAnnotation` with the store's name: the Supabase
/// starter's `@PostgrestQuery`) and with the annotations that complete it
/// (`@QueryAnnotationPart`: `@PostgrestUpdate`).
///
/// The store's part registers it in the data part's model of the module
/// before the scan; once the whole application is known, the data part
/// asks it for the `:#{...}` expressions of a method, which it compiles as
/// those of a `@Query`, for what the text names that the schema of the
/// migrations lacks, for what the method does wrong with its entity and
/// its result ([methodProblems]), and for the parameters whose classes
/// the starter reads ([objectParameters]). Every answer joins the
/// repository's other problems in one error.
abstract class StoreQuerySyntax {
  /// A syntax.
  const StoreQuerySyntax();

  /// The text of [annotation], the store's annotation on a method; `null`
  /// when the build cannot read it.
  String? textOf(DartObject annotation);

  /// The SpEL of the `:#{...}` places of [text], in the order of the text:
  /// what the starter evaluates at each call, the n-th value for the n-th
  /// place.
  List<String> expressions(String text);

  /// The SpEL of the `:#{...}` places of [part], an annotation that
  /// completes the query (`@PostgrestUpdate`), in its order: the starter
  /// evaluates them after those of the query's text. None by default.
  List<String> partExpressions(DartObject part) => const [];

  /// What [text] names that [schema] does not have, on the repository's
  /// [table]: a sentence each after [where]
  /// (`NoteRepository.byTag: @PostgrestQuery`); empty when everything is
  /// there or the schema cannot tell.
  List<String> schemaProblems(
    String text, {
    required String where,
    required DataSchema schema,
    required String table,
  });

  /// What [method] does wrong beyond its text's syntax: a result its kind
  /// cannot give, a property of its entity it needs and lacks, a window a
  /// `Pageable` already gives; a sentence each, naming
  /// [StoreQueryMethodSource.where]. None by default.
  List<String> methodProblems(StoreQueryMethodSource method) => const [];

  /// The parameters of [method] whose objects the starter reads property
  /// by property (`@PostgrestUpdate(':patch')`): the build describes
  /// their classes' getters. None by default.
  Iterable<String> objectParameters(StoreQueryMethodSource method) => const [];
}

/// A method with a store's own query, as the build knows it once the
/// application is scanned: what [StoreQuerySyntax.methodProblems] checks.
final class StoreQueryMethodSource {
  /// The method [where] with the query [annotation] (its [text]) and the
  /// annotations that complete it ([parts]), returning [shape] of
  /// [element] (null for nothing), with its [parameters] (the one that is
  /// a `Pageable` named [pageable]), on [entity].
  const StoreQueryMethodSource({
    required this.where,
    required this.text,
    required this.annotation,
    required this.annotationName,
    required this.parts,
    required this.shape,
    required this.element,
    required this.parameters,
    required this.pageable,
    required this.entity,
    required this.customNaming,
    this.scrollPosition,
    this.limit,
    this.inserts,
  });

  /// The parameter that is a `ScrollPosition`, where the `Window` the
  /// method returns starts; null for none.
  final String? scrollPosition;

  /// The parameter that is a `Limit`, the most rows the text reads; null
  /// for none.
  final String? limit;

  /// The parameter whose aggregates the method inserts (its annotation is
  /// marked `@QueryAnnotation(inserts: true)`); null for a query of rows.
  final String? inserts;

  /// `Repository.method`.
  final String where;

  /// The text of [annotation].
  final String text;

  /// The store's query annotation.
  final DartObject annotation;

  /// The name of its class: `PostgrestQuery`.
  final String annotationName;

  /// The annotations that complete it, with the names of their classes.
  final List<({DartObject annotation, String name})> parts;

  /// The shape of the result; `single` for a method that returns nothing.
  final ResultShape shape;

  /// What one row becomes (the element of a `List`, the type of a single
  /// result); null for a method that returns nothing.
  final DartType? element;

  /// The method's parameters, in order.
  final List<({String name, DartType type})> parameters;

  /// The parameter that is a `Pageable`; null for none.
  final String? pageable;

  /// The repository's entity, with its stored properties.
  final QueryEntity entity;

  /// Whether the application names columns its own way (a
  /// `NamingStrategy` bean): a column without `@Column` cannot be told.
  final bool customNaming;

  /// The column of [property] as the default naming strategy gives it:
  /// `@Column`'s, else the name in snake case; null when the application
  /// names columns its own way and `@Column` says none.
  String? columnOf(StoredProperty property) =>
      property.column ??
      (customNaming ? null : DataSchema.snakeCase(property.name));
}
