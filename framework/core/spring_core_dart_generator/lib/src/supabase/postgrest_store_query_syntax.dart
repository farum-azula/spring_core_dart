import 'package:analyzer/dart/constant/value.dart';
import 'package:spring_core_dart_generator/src/data/data_schema.dart';
import 'package:spring_core_dart_generator/src/data/store_query_syntax.dart';
import 'package:spring_core_dart_generator/src/supabase/postgrest_query_syntax.dart';

/// The language of `@PostgrestQuery`, the Supabase store's own query: the
/// query parameters of the REST API. The data part compiles the `:#{...}`
/// expressions of a text as those of a `@Query`, and reports the columns
/// and resources it names that the migrations lack.
///
/// ```dart
/// const syntax = PostgrestStoreQuerySyntax();
/// syntax.expressions('title=eq.:#{#title.trim()}'); // [#title.trim()]
/// ```
final class PostgrestStoreQuerySyntax extends StoreQuerySyntax {
  /// The syntax; it keeps no state.
  const PostgrestStoreQuerySyntax();

  @override
  String? textOf(DartObject annotation) =>
      annotation.getField('value')?.toStringValue();

  @override
  List<String> expressions(String text) =>
      PostgrestQuerySource.parse(text).expressions;

  @override
  List<String> schemaProblems(
    String text, {
    required String where,
    required DataSchema schema,
    required String table,
  }) => [
    for (final problem in postgrestSchemaProblems(
      PostgrestQuerySource.parse(text),
      schema,
      table,
    ))
      '$where ${problem.message}',
  ];
}
