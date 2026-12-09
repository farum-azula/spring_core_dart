import 'package:analyzer/dart/constant/value.dart';
import 'package:spring_core_dart_generator/src/data/data_schema.dart';

/// The query language of a store, for the build's check of the methods
/// annotated with the store's own query annotation (one whose class
/// carries `@QueryAnnotation` with the store's name: the Supabase
/// starter's `@PostgrestQuery`).
///
/// The store's part registers it in the data part's model of the module
/// before the scan; once the whole application is known, the data part
/// asks it for the `:#{...}` expressions of a text, which it compiles as
/// those of a `@Query`, and for what the text names that the schema of
/// the migrations lacks.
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
}
