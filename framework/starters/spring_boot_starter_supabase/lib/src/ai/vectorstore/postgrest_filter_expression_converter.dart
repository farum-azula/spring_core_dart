import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Turns a metadata filter of Spring AI's grammar into a logic tree of the
/// REST API (`and(...)`, `or(...)`, `not.and(...)`), on the JSON column
/// [column] of the rows: what `SupabaseVectorStore` sends as `and=(...)`
/// to its search function and to a delete.
///
/// It finds what `filterMatches` (the in-memory store) finds: a key
/// without a value never equals a value, passes `!=`, `<`, `<=` and
/// `NIN`, and fails `>` and `>=`, also under a `NOT` (each comparison says
/// so itself, as the database's `NULL` would not). Text and dates (as
/// Spring AI writes them, `2026-11-29T12:00:00Z`) compare as text
/// (`metadata->>key`), numbers and bools as JSON (`metadata->key`).
/// Every value is quoted, so commas, parentheses and dots in it are data;
/// a key that is not a plain name is quoted too, and one with a double
/// quote or a backslash is refused. A number that is no number (NaN, an
/// infinity) is refused.
///
/// ```dart
/// const converter = PostgrestFilterExpressionConverter();
/// final tree = converter.convert(
///   const FilterExpressionTextParser().parse("country == 'NL'"),
/// );
/// // and(metadata->>country.not.is.null,metadata->>country.eq."NL")
/// ```
///
/// Spring AI (Java): `PgVectorFilterExpressionConverter` (which writes a
/// `jsonpath` for PostgreSQL), for the REST API.
final class PostgrestFilterExpressionConverter {
  /// The converter of filters on [column].
  const PostgrestFilterExpressionConverter({this.column = 'metadata'});

  /// The JSON column the keys are read from.
  final String column;

  static final _plainKey = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

  /// The logic tree of [filter], without the parentheses of a top-level
  /// `and=(...)`.
  String convert(FilterOperand filter) => switch (filter) {
    FilterGroup(:final expression) => convert(expression),
    FilterExpression(:final operator, :final left, :final right) => _expression(
      operator,
      left,
      right,
    ),
    FilterKey() || FilterValue() => throw ArgumentError.value(
      filter,
      'filter',
      'is not an expression',
    ),
  };

  String _expression(
    FilterOperator operator,
    FilterOperand left,
    FilterOperand? right,
  ) {
    switch (operator) {
      case FilterOperator.and:
        return 'and(${convert(left)},${convert(right!)})';
      case FilterOperator.or:
        return 'or(${convert(left)},${convert(right!)})';
      case FilterOperator.not:
        return 'not.and(${convert(left)})';
      case FilterOperator.isNull:
        return '${_text(left)}.is.null';
      case FilterOperator.isNotNull:
        return '${_text(left)}.not.is.null';
      case FilterOperator.isIn || FilterOperator.notIn:
        final values = _value(right);
        if (values is! List) {
          throw ArgumentError.value(
            values,
            'filter',
            'is not a list for ${operator.name}',
          );
        }
        final each = [
          for (final value in values)
            _compare(
              operator == FilterOperator.isIn
                  ? FilterOperator.eq
                  : FilterOperator.ne,
              left,
              value,
            ),
        ];
        if (each.isEmpty) {
          // IN of nothing holds for no row, NIN of nothing for every row.
          final text = _text(left);
          return operator == FilterOperator.isIn
              ? 'and($text.is.null,$text.not.is.null)'
              : 'or($text.is.null,$text.not.is.null)';
        }
        if (each.length == 1) {
          return each.single;
        }
        return operator == FilterOperator.isIn
            ? 'or(${each.join(',')})'
            : 'and(${each.join(',')})';
      case _:
        return _compare(operator, left, _value(right));
    }
  }

  // One comparison of the key [left] with [value], two-valued.
  String _compare(FilterOperator operator, FilterOperand left, Object? value) {
    final text = _text(left);
    if (value == null) {
      // A missing value is less than any value and equal to null.
      return switch (operator) {
        FilterOperator.eq || FilterOperator.lte => '$text.is.null',
        FilterOperator.ne || FilterOperator.gt => '$text.not.is.null',
        FilterOperator.gte => 'or($text.is.null,$text.not.is.null)',
        _ => 'and($text.is.null,$text.not.is.null)',
      };
    }
    final key = value is num || value is bool ? _json(left) : text;
    final literal = _literal(value);
    final op = switch (operator) {
      FilterOperator.eq => 'eq',
      FilterOperator.ne => 'neq',
      FilterOperator.gt => 'gt',
      FilterOperator.gte => 'gte',
      FilterOperator.lt => 'lt',
      FilterOperator.lte => 'lte',
      _ => throw StateError('$operator'),
    };
    final comparison = '$key.$op.$literal';
    return switch (operator) {
      FilterOperator.eq ||
      FilterOperator.gt ||
      FilterOperator.gte => 'and($text.not.is.null,$comparison)',
      _ => 'or($text.is.null,$comparison)',
    };
  }

  String _text(FilterOperand key) => '$column->>${_key(key)}';

  String _json(FilterOperand key) => '$column->${_key(key)}';

  String _key(FilterOperand key) {
    if (key is! FilterKey) {
      throw ArgumentError.value(key, 'filter', 'is not a key');
    }
    var name = key.name;
    if (name.length >= 2 &&
        (name.startsWith('"') && name.endsWith('"') ||
            name.startsWith("'") && name.endsWith("'"))) {
      name = name.substring(1, name.length - 1);
    }
    if (_plainKey.hasMatch(name)) {
      return name;
    }
    if (name.isEmpty || name.contains('"') || name.contains(r'\')) {
      throw ArgumentError.value(
        name,
        'key',
        'A metadata key of a filter has no double quote and no backslash',
      );
    }
    return '"$name"';
  }

  static Object? _value(FilterOperand? value) {
    if (value is! FilterValue) {
      throw ArgumentError.value(value, 'filter', 'is not a value');
    }
    return value.value;
  }

  // [value] in double quotes, its double quotes and backslashes escaped.
  static String _literal(Object value) {
    final text = switch (value) {
      final double number when !number.isFinite => throw ArgumentError.value(
        number,
        'value',
        'A number of a filter is finite',
      ),
      final DateTime time =>
        '${time.toUtc().toIso8601String().substring(0, 19)}Z',
      _ => '$value',
    };
    return '"${text.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
  }
}
