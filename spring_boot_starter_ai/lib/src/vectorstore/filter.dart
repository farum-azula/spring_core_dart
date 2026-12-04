/// The operators of a metadata filter.
///
/// Spring AI (Java): `Filter.ExpressionType`.
enum FilterOperator {
  /// Both sides hold.
  and,

  /// One side holds.
  or,

  /// The key's value equals the value.
  eq,

  /// The key's value differs from the value.
  ne,

  /// Greater than.
  gt,

  /// Greater than or equal.
  gte,

  /// Less than.
  lt,

  /// Less than or equal.
  lte,

  /// The key's value is one of a list.
  isIn,

  /// The key's value is none of a list.
  notIn,

  /// The expression does not hold.
  not,

  /// The key has no value.
  isNull,

  /// The key has a value.
  isNotNull,
}

/// A part of a filter: a key, a value, an expression or a group.
///
/// Spring AI (Java): `Filter.Operand`.
sealed class FilterOperand {
  const FilterOperand();
}

/// A metadata key, such as `country` (or `author.name` for a nested one).
final class FilterKey extends FilterOperand {
  /// The key [name].
  const FilterKey(this.name);

  /// The key.
  final String name;

  @override
  String toString() => name;
}

/// A value to compare with: a string, a number, a bool, or a list of them.
final class FilterValue extends FilterOperand {
  /// The value [value].
  const FilterValue(this.value);

  /// The value.
  final Object? value;

  @override
  String toString() => value is String ? "'$value'" : '$value';
}

/// An expression: [left] [operator] [right] (only [left] for `not`,
/// `isNull` and `isNotNull`).
///
/// Spring AI (Java): `Filter.Expression`.
final class FilterExpression extends FilterOperand {
  /// The expression.
  const FilterExpression(this.operator, this.left, [this.right]);

  /// The operator.
  final FilterOperator operator;

  /// The left side: a key, or an expression for `and`, `or`, `not`.
  final FilterOperand left;

  /// The right side: a value, or an expression; `null` for the unary
  /// operators.
  final FilterOperand? right;

  @override
  String toString() => switch (operator) {
    FilterOperator.not => 'NOT($left)',
    FilterOperator.isNull => '$left IS NULL',
    FilterOperator.isNotNull => '$left IS NOT NULL',
    _ => '$left ${operator.name} $right',
  };
}

/// An expression in parentheses.
///
/// Spring AI (Java): `Filter.Group`.
final class FilterGroup extends FilterOperand {
  /// The group of [expression].
  const FilterGroup(this.expression);

  /// The expression.
  final FilterExpression expression;

  @override
  String toString() => '($expression)';
}

/// Builds filter expressions in code.
///
/// ```dart
/// // country == 'UK' && year >= 2020
/// const b = FilterExpressionBuilder();
/// final FilterExpression recentUkBooks = b.and(
///   b.eq('country', 'UK'),
///   b.gte('year', 2020),
/// );
/// ```
///
/// Spring AI (Java): `FilterExpressionBuilder` (`in` and `nin` are
/// [isIn] and [notIn], `in` being a Dart keyword).
final class FilterExpressionBuilder {
  /// The builder.
  const FilterExpressionBuilder();

  /// [key] == [value].
  FilterExpression eq(String key, Object? value) =>
      _compare(FilterOperator.eq, key, value);

  /// [key] != [value].
  FilterExpression ne(String key, Object? value) =>
      _compare(FilterOperator.ne, key, value);

  /// [key] > [value].
  FilterExpression gt(String key, Object value) =>
      _compare(FilterOperator.gt, key, value);

  /// [key] >= [value].
  FilterExpression gte(String key, Object value) =>
      _compare(FilterOperator.gte, key, value);

  /// [key] < [value].
  FilterExpression lt(String key, Object value) =>
      _compare(FilterOperator.lt, key, value);

  /// [key] <= [value].
  FilterExpression lte(String key, Object value) =>
      _compare(FilterOperator.lte, key, value);

  /// [key] is one of [values].
  FilterExpression isIn(String key, List<Object?> values) =>
      _compare(FilterOperator.isIn, key, List<Object?>.unmodifiable(values));

  /// [key] is none of [values].
  FilterExpression notIn(String key, List<Object?> values) =>
      _compare(FilterOperator.notIn, key, List<Object?>.unmodifiable(values));

  /// [left] and [right].
  FilterExpression and(FilterOperand left, FilterOperand right) =>
      FilterExpression(FilterOperator.and, left, right);

  /// [left] or [right].
  FilterExpression or(FilterOperand left, FilterOperand right) =>
      FilterExpression(FilterOperator.or, left, right);

  /// Not [operand].
  FilterExpression not(FilterOperand operand) =>
      FilterExpression(FilterOperator.not, operand);

  /// [key] has no value.
  FilterExpression isNull(String key) =>
      FilterExpression(FilterOperator.isNull, FilterKey(key));

  /// [key] has a value.
  FilterExpression isNotNull(String key) =>
      FilterExpression(FilterOperator.isNotNull, FilterKey(key));

  /// [expression] in parentheses.
  FilterGroup group(FilterExpression expression) => FilterGroup(expression);

  FilterExpression _compare(
    FilterOperator operator,
    String key,
    Object? value,
  ) => FilterExpression(operator, FilterKey(key), FilterValue(value));
}

/// Reads a filter written as text, in Spring AI's grammar: comparisons
/// (`==`, `!=`, `>`, `>=`, `<`, `<=`), `IN`, `NIN` and `NOT IN` with a
/// list, `IS NULL` and `IS NOT NULL`, `AND` (`&&`), `OR` (`||`), `NOT`
/// (also `!`), parentheses and a `WHERE` before it all, if any; the
/// keywords in capitals or in small letters. A key is a name, `a.b`, or
/// quoted (`'author name'`); a value a string in single or double quotes
/// (`\'`, `\"` and `\\` escaped), an integer (`20`, `-3`, `5L`), a
/// decimal (`-15.6`, `.5`), `true` or `false`.
///
/// ```dart
/// FilterExpression recentBooks() => const FilterExpressionTextParser().parse(
///   "country == 'UK' AND year >= 2020 AND genre IN ['drama', 'poetry']",
/// );
/// ```
///
/// `AND` binds tighter than `OR`; a `NOT` takes all that follows it to the
/// end of its parentheses (`NOT a == 1 AND b == 2` is
/// `NOT (a == 1 AND b == 2)`), as in Spring AI. An expression deeper than
/// [maxDepth] (its parentheses, `NOT`s and `AND`s and `OR`s together) is
/// refused: a filter may come from a request, and its tree is walked
/// recursively.
///
/// A filter is data to compare with, never code: a store turns it into a
/// query with parameters.
///
/// Spring AI (Java): `FilterExpressionTextParser` (without its cache).
final class FilterExpressionTextParser {
  /// The parser.
  const FilterExpressionTextParser();

  /// The deepest expression read.
  ///
  /// Spring AI (Java): `MAX_EXPRESSION_DEPTH`.
  static const maxDepth = 100;

  /// The expression of [text]; a [FormatException] at the first error.
  FilterExpression parse(String text) {
    if (text.trim().isEmpty) {
      throw FormatException('An empty filter expression', text);
    }
    final parser = _Parser(text);
    final expression = parser.where();
    return switch (expression) {
      final FilterExpression e => e,
      final FilterGroup g => g.expression,
      _ => throw FormatException('Not a filter expression', text),
    };
  }
}

final class _Parser {
  _Parser(this.text) : _tokens = _tokenize(text) {
    _checkDepth();
  }

  final String text;
  final List<_Token> _tokens;
  int _at = 0;

  _Token get _peek => _tokens[_at];

  _Token _next() => _tokens[_at++];

  bool _accept(String keyword) {
    if (_peek.isKeyword(keyword)) {
      _at++;
      return true;
    }
    return false;
  }

  void _expect(String keyword) {
    if (!_accept(keyword)) {
      _fail('expected "$keyword"');
    }
  }

  Never _fail(String message) =>
      throw FormatException('$message at "${_peek.text}"', text, _peek.offset);

  FilterOperand where() {
    _accept('WHERE');
    final expression = orExpression();
    if (_peek.kind != _Kind.end) {
      _fail('unexpected text');
    }
    return expression;
  }

  FilterOperand orExpression() {
    var left = andExpression();
    while (_accept('OR')) {
      left = FilterExpression(FilterOperator.or, left, andExpression());
    }
    return left;
  }

  FilterOperand andExpression() {
    var left = unary();
    while (_accept('AND')) {
      left = FilterExpression(FilterOperator.and, left, unary());
    }
    return left;
  }

  FilterOperand unary() {
    if (_accept('NOT')) {
      return FilterExpression(FilterOperator.not, orExpression());
    }
    if (_accept('(')) {
      final inner = orExpression();
      _expect(')');
      return switch (inner) {
        final FilterExpression e => FilterGroup(e),
        final FilterGroup g => FilterGroup(g.expression),
        _ => inner,
      };
    }
    return comparison();
  }

  FilterOperand comparison() {
    final key = _next();
    if (!(key.kind == _Kind.identifier && !key.isAnyKeyword) &&
        key.kind != _Kind.string) {
      _at--;
      _fail('expected a key');
    }
    final left = FilterKey(key.text);
    if (_accept('IS')) {
      final negated = _accept('NOT');
      _expect('NULL');
      return FilterExpression(
        negated ? FilterOperator.isNotNull : FilterOperator.isNull,
        left,
      );
    }
    final FilterOperator operator;
    if (_accept('IN')) {
      operator = FilterOperator.isIn;
    } else if (_accept('NIN')) {
      operator = FilterOperator.notIn;
    } else if (_accept('NOT')) {
      _expect('IN');
      operator = FilterOperator.notIn;
    } else {
      operator = switch (_next().text) {
        '==' => FilterOperator.eq,
        '!=' => FilterOperator.ne,
        '>' => FilterOperator.gt,
        '>=' => FilterOperator.gte,
        '<' => FilterOperator.lt,
        '<=' => FilterOperator.lte,
        _ => (() {
          _at--;
          _fail('expected an operator');
        })(),
      };
    }
    if (operator == FilterOperator.isIn || operator == FilterOperator.notIn) {
      _expect('[');
      final values = <Object?>[_value()];
      while (_accept(',')) {
        values.add(_value());
      }
      _expect(']');
      return FilterExpression(
        operator,
        left,
        FilterValue(List<Object?>.unmodifiable(values)),
      );
    }
    return FilterExpression(operator, left, FilterValue(_value()));
  }

  Object? _value() {
    final negative = _accept('-');
    final sign = negative || _accept('+');
    final token = _next();
    if (token.kind == _Kind.number) {
      final digits = token.text;
      final value = digits.endsWith('L') || digits.endsWith('l')
          ? int.parse(digits.substring(0, digits.length - 1))
          : num.parse(digits.startsWith('.') ? '0$digits' : digits);
      return negative ? -value : value;
    }
    if (!sign) {
      if (token.kind == _Kind.string) {
        return token.text;
      }
      if (token.isKeyword('TRUE')) {
        return true;
      }
      if (token.isKeyword('FALSE')) {
        return false;
      }
    }
    _at--;
    _fail('expected a value');
  }

  // Refuses an expression whose tree would be deeper than maxDepth, in
  // one pass over the tokens: the open parentheses and the NOTs waiting
  // for their operand, and the ANDs and ORs read (each a level of the
  // tree its chain makes), bound the depth.
  //
  // Spring AI (Java): `FilterExpressionTextParser.checkExpressionDepth`.
  void _checkDepth() {
    final frames = <bool>[];
    var joins = 0;
    var operandStart = true;
    void closeNots() {
      while (frames.isNotEmpty && !frames.last) {
        frames.removeLast();
      }
    }

    for (final token in _tokens) {
      if (token.isKeyword('(')) {
        frames.add(true);
        operandStart = true;
      } else if (token.isKeyword(')')) {
        closeNots();
        if (frames.isNotEmpty) {
          frames.removeLast();
        }
        operandStart = false;
      } else if (token.isKeyword('NOT') && operandStart) {
        frames.add(false);
        operandStart = true;
      } else if (token.isKeyword('AND') || token.isKeyword('OR')) {
        joins++;
        closeNots();
        operandStart = true;
      } else {
        operandStart = token.isKeyword('WHERE');
      }
      if (frames.length + joins > FilterExpressionTextParser.maxDepth) {
        throw FormatException(
          'The filter expression is too complex: its parentheses, NOTs, '
          'ANDs and ORs are deeper than '
          '${FilterExpressionTextParser.maxDepth}',
          text,
          token.offset,
        );
      }
    }
  }

  static final _number = RegExp(r'(\d+\.\d*|\.\d+|\d+[lL]?)');
  static final _word = RegExp('[A-Za-z_][A-Za-z0-9_.]*');

  static List<_Token> _tokenize(String text) {
    final tokens = <_Token>[];
    var i = 0;
    while (i < text.length) {
      final char = text[i];
      if (char.trim().isEmpty) {
        i++;
        continue;
      }
      final start = i;
      if (char == "'" || char == '"') {
        final buffer = StringBuffer();
        i++;
        while (i < text.length && text[i] != char) {
          if (text[i] == r'\' && i + 1 < text.length) {
            final escaped = text[i + 1];
            if (escaped != char && escaped != r'\') {
              buffer.write(r'\');
            }
            i++;
          }
          buffer.write(text[i]);
          i++;
        }
        if (i >= text.length) {
          throw FormatException('An unclosed string', text, start);
        }
        i++;
        tokens.add(_Token(_Kind.string, buffer.toString(), start));
        continue;
      }
      final two = i + 1 < text.length ? text.substring(i, i + 2) : '';
      if (const ['==', '!=', '>=', '<=', '&&', '||'].contains(two)) {
        tokens.add(_Token(_Kind.symbol, two, start));
        i += 2;
        continue;
      }
      if ('<>!()[],+-'.contains(char)) {
        tokens.add(_Token(_Kind.symbol, char, start));
        i++;
        continue;
      }
      final number = _number.matchAsPrefix(text, i);
      if (number != null) {
        tokens.add(_Token(_Kind.number, number[0]!, start));
        i = number.end;
        continue;
      }
      final word = _word.matchAsPrefix(text, i);
      if (word != null) {
        tokens.add(_Token(_Kind.identifier, word[0]!, start));
        i = word.end;
        continue;
      }
      throw FormatException('Unexpected character "$char"', text, i);
    }
    tokens.add(_Token(_Kind.end, '', text.length));
    return tokens;
  }
}

enum _Kind { identifier, string, number, symbol, end }

final class _Token {
  const _Token(this.kind, this.text, this.offset);

  // The keywords, in capitals or in small letters, and the symbols that
  // are the same as one.
  static const _keywords = {
    'WHERE',
    'AND',
    'OR',
    'NOT',
    'IN',
    'NIN',
    'IS',
    'NULL',
    'TRUE',
    'FALSE',
  };
  static const _symbols = {'&&': 'AND', '||': 'OR', '!': 'NOT'};

  final _Kind kind;
  final String text;
  final int offset;

  // Whether the token is a keyword (a key of that name is quoted).
  bool get isAnyKeyword =>
      _keywords.contains(text) ||
      (text == text.toLowerCase() && _keywords.contains(text.toUpperCase()));

  // Whether the token is [keyword] (given in capitals) or its symbol.
  bool isKeyword(String keyword) => switch (kind) {
    _Kind.symbol => text == keyword || _symbols[text] == keyword,
    _Kind.identifier => text == keyword || text == keyword.toLowerCase(),
    _ => false,
  };
}

/// Whether [metadata] passes [filter], for a store that filters in memory
/// (`SimpleVectorStore`), as Spring AI's: a key is the whole name (`a.b`
/// is the key `a.b`, not `b` of `a`); a missing key's value is less than
/// any value (it passes `ne`, `lt`, `lte` and `NIN`); numbers compare as
/// numbers, strings and bools with their own kind, a `DateTime` as its
/// text in UTC (`2026-11-29T12:00:00Z`, as Spring AI writes a date in
/// metadata); values of other kinds that are not equal throw an
/// [ArgumentError], the search failing.
///
/// Spring AI (Java): `SimpleVectorStoreFilterExpressionEvaluator`.
bool filterMatches(FilterOperand filter, Map<String, Object?> metadata) {
  switch (filter) {
    case FilterGroup(:final expression):
      return filterMatches(expression, metadata);
    case FilterExpression(:final operator, :final left, :final right):
      switch (operator) {
        case FilterOperator.and:
          return filterMatches(left, metadata) &&
              filterMatches(right!, metadata);
        case FilterOperator.or:
          return filterMatches(left, metadata) ||
              filterMatches(right!, metadata);
        case FilterOperator.not:
          return !filterMatches(left, metadata);
        case FilterOperator.isNull:
          return _valueOf(left, metadata) == null;
        case FilterOperator.isNotNull:
          return _valueOf(left, metadata) != null;
        case FilterOperator.isIn || FilterOperator.notIn:
          final actual = _normalized(_valueOf(left, metadata));
          final values = _filterValue(right!);
          if (values is! List) {
            throw ArgumentError.value(
              values,
              'filter',
              'is not a list for ${operator.name}',
            );
          }
          final found = values.any(
            (value) => _compare(actual, _normalized(value)) == 0,
          );
          return operator == FilterOperator.isIn ? found : !found;
        case _:
          final order = _compare(
            _normalized(_valueOf(left, metadata)),
            _filterValue(right!),
          );
          return switch (operator) {
            FilterOperator.eq => order == 0,
            FilterOperator.ne => order != 0,
            FilterOperator.gt => order > 0,
            FilterOperator.gte => order >= 0,
            FilterOperator.lt => order < 0,
            _ => order <= 0,
          };
      }
    case FilterKey() || FilterValue():
      throw ArgumentError.value(filter, 'filter', 'is not an expression');
  }
}

// The key's value; a key in quotes is read without them.
Object? _valueOf(FilterOperand key, Map<String, Object?> metadata) {
  if (key is! FilterKey) {
    throw ArgumentError.value(key, 'filter', 'is not a key');
  }
  var name = key.name;
  if (name.length >= 2 &&
      (name.startsWith('"') && name.endsWith('"') ||
          name.startsWith("'") && name.endsWith("'"))) {
    name = name.substring(1, name.length - 1);
  }
  return metadata[name];
}

Object? _filterValue(FilterOperand value) {
  if (value is! FilterValue) {
    throw ArgumentError.value(value, 'filter', 'is not a value');
  }
  return _normalized(value.value);
}

Object? _normalized(Object? value) => switch (value) {
  final DateTime time => '${time.toUtc().toIso8601String().substring(0, 19)}Z',
  _ => value,
};

// The order of a metadata value and a filter's: no value before any;
// numbers as numbers; equal values; then values of a kind that orders.
int _compare(Object? actual, Object? expected) {
  if (actual == null || expected == null) {
    return actual == expected ? 0 : (actual == null ? -1 : 1);
  }
  if (actual is num && expected is num) {
    return actual.toDouble().compareTo(expected.toDouble());
  }
  if (actual == expected) {
    return 0;
  }
  return switch ((actual, expected)) {
    (final String a, final String b) => a.compareTo(b),
    (final bool a, final bool b) => a == b ? 0 : (a ? 1 : -1),
    _ => throw ArgumentError(
      'Cannot compare values of the kinds ${actual.runtimeType} and '
      '${expected.runtimeType}',
    ),
  };
}

/// Turns a filter into the `WHERE` clause of a store's SQL with its
/// values as parameters, never written into the SQL: [keyReference] says
/// how a metadata key is read (`metadata->>'country'`,
/// `json_extract(metadata, '$.country')`) and [placeholder] how a
/// parameter is written (`$1`, `?`).
///
/// Spring AI (Java): `AbstractFilterExpressionConverter` (whose stores
/// mostly write the values into the query text).
abstract class SqlFilterExpressionConverter {
  /// A converter.
  const SqlFilterExpressionConverter();

  /// The SQL that reads the metadata [key] (validated by [checkKey]).
  String keyReference(String key);

  /// The placeholder of the parameter at [index] (from 0).
  String placeholder(int index);

  /// Throws for a key that is not a plain name (letters, digits, `_` and
  /// dots): a key goes into the SQL, so only safe ones are allowed.
  String checkKey(String key) {
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*)*$')
        .hasMatch(key)) {
      throw ArgumentError.value(key, 'key', 'is not a plain metadata key');
    }
    return key;
  }

  /// The clause of [filter] and its parameters, in order.
  (String sql, List<Object?> parameters) convert(FilterOperand filter) {
    final parameters = <Object?>[];
    final sql = _sql(filter, parameters);
    return (sql, List.unmodifiable(parameters));
  }

  String _sql(FilterOperand filter, List<Object?> parameters) {
    String param(Object? value) {
      parameters.add(value);
      return placeholder(parameters.length - 1);
    }

    switch (filter) {
      case FilterGroup(:final expression):
        return '(${_sql(expression, parameters)})';
      case FilterExpression(:final operator, :final left, :final right):
        switch (operator) {
          case FilterOperator.and:
            return '${_sql(left, parameters)} AND ${_sql(right!, parameters)}';
          case FilterOperator.or:
            return '(${_sql(left, parameters)} OR ${_sql(right!, parameters)})';
          case FilterOperator.not:
            return 'NOT (${_sql(left, parameters)})';
          case FilterOperator.isNull:
            return '${_key(left)} IS NULL';
          case FilterOperator.isNotNull:
            return '${_key(left)} IS NOT NULL';
          case _:
            final key = keyReference(checkKey((left as FilterKey).name));
            final value = (right! as FilterValue).value;
            return switch (operator) {
              FilterOperator.eq => '$key = ${param(value)}',
              FilterOperator.ne => '$key <> ${param(value)}',
              FilterOperator.gt => '$key > ${param(value)}',
              FilterOperator.gte => '$key >= ${param(value)}',
              FilterOperator.lt => '$key < ${param(value)}',
              FilterOperator.lte => '$key <= ${param(value)}',
              FilterOperator.isIn => '$key IN (${_list(value, param)})',
              FilterOperator.notIn => '$key NOT IN (${_list(value, param)})',
              _ => throw StateError('$operator'),
            };
        }
      case FilterKey() || FilterValue():
        throw ArgumentError.value(filter, 'filter', 'is not an expression');
    }
  }

  String _key(FilterOperand key) =>
      keyReference(checkKey((key as FilterKey).name));

  static String _list(Object? values, String Function(Object? value) param) =>
      [for (final value in values! as List) param(value)].join(', ');
}
