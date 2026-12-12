import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_criteria.dart';

/// The text of a `@PostgrestQuery`, read once: its parameters, each a key
/// and a value, and in the values the places of the method's arguments:
/// a parameter (`:name`) or a SpEL expression (`:#{...}`), and the table
/// of the repository's entity (`#{#entityName}`).
///
/// It reads the text as the build checks it, so a text the build accepts
/// is one it binds: an argument goes after an operator (`eq.:title`), in a
/// list (`in.(:ids)`) or as the value of `limit` and `offset`; anywhere
/// else it would be syntax, and is a mistake.
///
/// ```dart
/// final text = PostgrestQueryText.parse('tag=eq.:tag&or=(a.eq.:a,b.in.:b)');
/// text.bind(
///   {'tag': 'x', 'a': 'y,z', 'b': [1, 2]},
///   const PostgrestCriteria(),
///   where: 'Notes.byTag',
///   entityName: 'notes',
/// );
/// // tag=eq.x, or=(a.eq."y,z",b.in.(1,2))
/// ```
final class PostgrestQueryText {
  PostgrestQueryText._(
    this._parameters,
    this._problems,
    this._keyNames,
    this.expressions,
  );

  /// Reads [text]; what is wrong with it is told by [problemsFor].
  factory PostgrestQueryText.parse(String text) {
    final reader = _Reader(text)..read();
    return PostgrestQueryText._(
      reader.parameters,
      reader.problems,
      reader.keyNames,
      List.unmodifiable(reader.expressions),
    );
  }

  final List<_Parameter> _parameters;
  final List<String> _problems;

  // The `:name`s written in the names of query parameters (a mistake of
  // their own): not ones the text leaves out.
  final Set<String> _keyNames;

  /// The SpEL of the `:#{...}` places, in the order of the text: the
  /// repository evaluates them at each call and gives their values to
  /// [bind].
  final List<String> expressions;

  /// The names of the query parameters, in the order of the text: `select`,
  /// `order`, the columns of the filters (`title`, `settings->>theme`), the
  /// logical groups (`or`), those of an embedded resource
  /// (`lines.order`).
  List<String> get keys => [
    for (final parameter in _parameters)
      [
        for (final segment in parameter.key)
          if (segment is _EntityName) '#{#entityName}' else segment,
      ].join(),
  ];

  /// The keys of the query parameters that filter the rows of the table
  /// itself: a column (`title`, `settings->>theme`) or a logical group
  /// (`or`, `and`, `not.or`), not `select`, `order`, `limit`, `offset`
  /// nor a filter of an embedded resource (`lines.family`). A write needs
  /// one.
  List<String> get filters => [
    for (final key in keys)
      if (!_once.contains(key) &&
          (!key.contains('.') || key == 'not.or' || key == 'not.and'))
        key,
  ];

  /// The names of the method's parameters the `:name` places use, in
  /// order.
  Set<String> get names => {
    for (final parameter in _parameters)
      for (final segment in parameter.value)
        if (segment is _Placeholder) ?segment.name,
  };

  /// The ones of [parameters] (the method's, in order) the text uses: by
  /// `:name`, and in its expressions by `#name`, `#p0` or `#a0`; all of
  /// them when an expression reads the arguments as a whole (`#root`,
  /// `[0]`).
  Set<String> usedOf(List<String> parameters) {
    final used = {...names, ..._keyNames};
    for (final expression in expressions) {
      final (:variables, :all) = _spelReads(expression);
      if (all) {
        return {...used, ...parameters};
      }
      for (final variable in variables) {
        final index = _argumentVariable.firstMatch(variable);
        if (index == null) {
          used.add(variable);
        } else if (int.parse(index[1]!) case final i
            when i < parameters.length) {
          used.add(parameters[i]);
        }
      }
    }
    return used;
  }

  /// What is wrong with the text for a method with [parameters], a
  /// sentence each after [where] (`NoteRepository.byTag: @PostgrestQuery`):
  /// its own mistakes, a `:name` that names no parameter, a parameter it
  /// leaves out that is not among [usedElsewhere] (those the
  /// `@PostgrestUpdate` of the method uses).
  List<String> problemsFor(
    String where,
    List<String> parameters, {
    Set<String> usedElsewhere = const {},
  }) {
    final used = {...usedOf(parameters), ...usedElsewhere};
    final known = parameters.isEmpty
        ? 'it has none'
        : 'its parameters: ${parameters.join(', ')}';
    return [
      for (final problem in _problems) '$where $problem',
      for (final name in names)
        if (!parameters.contains(name))
          '$where names :$name, which is no parameter of the method ($known)',
      for (final parameter in parameters)
        if (!used.contains(parameter)) _leftOut(where, parameter),
    ];
  }

  static String _leftOut(String where, String parameter) =>
      "$where leaves out the parameter '$parameter': write :$parameter "
      'where its value goes, or remove the parameter';

  /// The places (`:ids`, `:#{#ids}`) whose value, among the [arguments]
  /// and the [expressions] (as for [bind]), is an empty collection: a
  /// list such as `in.()`, which matches no row.
  List<String> emptyCollections(
    Map<String, Object?> arguments,
    List<Object?> expressions,
  ) => [
    for (final parameter in _parameters)
      for (final segment in parameter.value)
        if (segment is _Placeholder &&
            segment.isEmptyCollection(arguments, expressions))
          segment.shown,
  ];

  /// The query parameters with the [arguments] (by the names of the
  /// method's parameters) in place of their `:name`, the values of the
  /// [expressions] (in the order of [expressions]'s places) in place of
  /// their `:#{...}`, and [entityName] in place of `#{#entityName}`,
  /// written by [values]: a value after an operator as it is, one in a
  /// group or a list quoted, a collection as a list.
  ///
  /// Throws an [InvalidDataAccessApiUsageException] for a null anywhere
  /// but after `is.`, and for an expression without a value ([where] names
  /// the method).
  List<MapEntry<String, String>> bind(
    Map<String, Object?> arguments,
    PostgrestCriteria values, {
    required String where,
    required String entityName,
    List<Object?> expressions = const [],
  }) {
    String write(List<Object> segments) {
      final out = StringBuffer();
      for (final segment in segments) {
        out.write(switch (segment) {
          final _Placeholder placeholder => placeholder.bound(
            arguments,
            expressions,
            values,
            where: where,
          ),
          _EntityName() => entityName,
          _ => segment,
        });
      }
      return out.toString();
    }

    return [
      for (final parameter in _parameters)
        MapEntry(write(parameter.key), write(parameter.value)),
    ];
  }
}

// The parameters given once: twice would leave the API to pick one.
const _once = {'select', 'order', 'limit', 'offset'};

// The parameters whose values name columns, not data (also those of an
// embedded resource: `lines.order`).
const _namesColumns = {'select', 'order'};

// The operators of the REST API.
const _operators = {
  'eq', 'neq', 'gt', 'gte', 'lt', 'lte', 'like', 'ilike', 'match', 'imatch',
  'in', 'is', 'isdistinct', 'fts', 'plfts', 'phfts', 'wfts', 'cs', 'cd',
  'ov', 'sl', 'sr', 'nxr', 'nxl', 'adj', //
};

// A character after which a `:` is text: an alias (`section:sections`), a
// time (`10:30`), a cast (`::int`).
final _wordOrColon = RegExp('[A-Za-z0-9_:]');

final _identifier = RegExp('[A-Za-z_][A-Za-z0-9_]*');

final _argumentVariable = RegExp(r'^[pa](\d+)$');

final class _Parameter {
  _Parameter(this.key, this.value);

  // Text (`String`) and the table (`_EntityName`), in order.
  final List<Object> key;

  // Text, the table and places (`_Placeholder`), in order.
  final List<Object> value;
}

// The table of the repository's entity: `#{#entityName}`.
final class _EntityName {
  const _EntityName();
}

// The place of an argument in a value: a parameter of the method (`:name`)
// or the [index]-th expression (`:#{...}`).
final class _Placeholder {
  _Placeholder({
    required this.inBrackets,
    required this.enclosed,
    required this.afterIs,
    required this.operand,
    this.name,
    this.expression,
    this.index = -1,
  });

  // What the operator reads its operand as: the value is data in it.
  final _Operand operand;

  final String? name;

  final String? expression;

  final int index;

  // Inside a group or a list, where text is quoted.
  final bool inBrackets;

  // Alone between the brackets of a list (`in.(:ids)`, `cs.{:tags}`): a
  // collection gives its items.
  final bool enclosed;

  // After `is.`, the one operator a null goes with.
  final bool afterIs;

  String get shown => name != null ? ':$name' : ':#{$expression}';

  // Whether the value of this place is a collection without items.
  bool isEmptyCollection(
    Map<String, Object?> arguments,
    List<Object?> expressions,
  ) {
    final value = name != null
        ? arguments[name]
        : index < expressions.length
        ? expressions[index]
        : null;
    return value is Iterable<Object?> && value is! TypedData && value.isEmpty;
  }

  String bound(
    Map<String, Object?> arguments,
    List<Object?> expressions,
    PostgrestCriteria values, {
    required String where,
  }) {
    final Object? value;
    if (name case final name?) {
      value = arguments[name];
    } else if (index < expressions.length) {
      value = expressions[index];
    } else {
      throw InvalidDataAccessApiUsageException(
        '$where: no value was given for $shown',
      );
    }
    if (value == null) {
      if (!afterIs) {
        throw InvalidDataAccessApiUsageException(
          '$where: the ${name != null ? 'argument' : 'value'} of $shown is '
          'null, and the text compares with it: eq.null compares with the '
          'text "null". Write the condition is.$shown for a null, or pass a '
          'value',
        );
      }
      return 'null';
    }
    Object? data(Object? item) => operand == _Operand.value
        ? item
        : operand.literal(values.scalar(item), '$where: the value of $shown');
    if (value is Iterable<Object?> && value is! TypedData) {
      final items = value.map((item) => values.quoted(data(item))).join(',');
      return enclosed ? items : '($items)';
    }
    return inBrackets ? values.quoted(data(value)) : values.scalar(data(value));
  }
}

// What an operator reads its operand as, and how a value is written in it
// to be data: what a caller passes is matched as it is, never read as the
// operator's syntax (a wildcard, a regular expression, a query of words).
enum _Operand {
  // `eq`, `in` and the others: the value as it is.
  value,

  // `like`, `ilike`: a LIKE pattern, whose wildcards the text gives
  // (`ilike.*:q*`); the value's `%`, `_` and `\` match themselves.
  likePattern,

  // `match`, `imatch`: a regular expression, whose syntax the text gives
  // (`imatch.^:prefix`); the value's characters match themselves.
  regularExpression,

  // `fts`: a query of `to_tsquery`; each word of the value is a word that
  // must be found, never an operator (`!`, `|`, `<->`, `:*`).
  words;

  // [text] written as data in the operand; [what] names the value.
  String literal(String text, String what) => switch (this) {
    value => text,
    likePattern => _likeLiteral(text, what),
    regularExpression => text.replaceAllMapped(
      RegExp(r'[\\.^$|?*+()\[\]{}]'),
      (match) => '\\${match[0]}',
    ),
    words => [
      for (final word in text.split(RegExp(r'\s+')))
        if (word.isNotEmpty)
          "'${word.replaceAll(r'\', r'\\').replaceAll("'", "''")}'",
    ].join(' & '),
  };

  // The API reads every `*` of a LIKE pattern as `%` and has no way to say
  // a literal one, so a value with one cannot be data there.
  static String _likeLiteral(String text, String what) {
    if (text.contains('*')) {
      throw InvalidDataArgumentException(
        '$what holds a *, which the REST API reads as a wildcard after like '
        'and ilike and has no way to say as a character: a value there '
        "cannot hold one (a pattern of the caller is a derived query's Like)",
      );
    }
    return text.replaceAllMapped(
      RegExp(r'[\\%_]'),
      (match) => '\\${match[0]}',
    );
  }
}

// Reads a text into its parameters, the places in them and its mistakes.
final class _Reader {
  _Reader(this.text);

  final String text;
  final parameters = <_Parameter>[];
  final problems = <String>[];
  final keyNames = <String>{};
  final expressions = <String>[];

  void read() {
    final begin = text.startsWith('?') ? 1 : 0;
    if (text.substring(begin).trim().isEmpty) {
      problems.add(
        'has no text: write the query parameters of the REST API, '
        'select=*&title=eq.:title',
      );
      return;
    }
    final given = <String>{};
    for (final (from, to) in _pairs(begin)) {
      _pair(from, to, given);
    }
  }

  // The parameters of the text, split at every `&` but one in quoted text
  // inside brackets (`in.("a&b")`) or in an expression (`:#{#a && #b}`).
  List<(int, int)> _pairs(int begin) {
    final pairs = <(int, int)>[];
    var start = begin;
    var depth = 0;
    var quoted = false;
    for (var i = begin; i < text.length; i++) {
      final c = text[i];
      if (quoted) {
        if (c == r'\') {
          i++;
        } else if (c == '"') {
          quoted = false;
        }
        continue;
      }
      if (text.startsWith(':#{', i) || text.startsWith('#{', i)) {
        final close = _closingBrace(text, i + (c == ':' ? 3 : 2));
        i = close < 0 ? text.length : close;
        continue;
      }
      switch (c) {
        case '"' when depth > 0:
          quoted = true;
        case '(' || '{':
          depth++;
        case ')' || '}' when depth > 0:
          depth--;
        case '&':
          pairs.add((start, i));
          start = i + 1;
      }
    }
    return pairs..add((start, text.length));
  }

  void _pair(int from, int to, Set<String> given) {
    final pair = text.substring(from, to);
    if (pair.isEmpty) {
      problems.add('has an empty parameter: two & in a row, or one at an end');
      return;
    }
    final equals = pair.indexOf('=');
    if (equals < 0) {
      problems.add('has the parameter "$pair" without a value: $pair=...');
      return;
    }
    if (equals == 0) {
      problems.add('has a value without a name: "$pair"');
      return;
    }
    final key = pair.substring(0, equals);
    if (_once.contains(key) && !given.add(key)) {
      problems.add('gives $key twice');
    }
    final keyEnd = from + equals;
    parameters.add(
      _Parameter(_key(from, keyEnd), _value(keyEnd + 1, to, key)),
    );
  }

  // The key at [from]..[end]: a place there is a mistake, the key names a
  // column.
  List<Object> _key(int from, int end) {
    final segments = <Object>[];
    final literal = StringBuffer();
    void flush() {
      if (literal.isNotEmpty) {
        segments.add(literal.toString());
        literal.clear();
      }
    }

    for (var i = from; i < end; i++) {
      final c = text[i];
      if (c == '#' && i + 1 < end && text[i + 1] == '{') {
        flush();
        final (template, stop) = _template(i, end);
        if (template) {
          segments.add(const _EntityName());
        }
        i = stop - 1;
        continue;
      }
      final before = i == from ? null : text[i - 1];
      if (c == ':' && (before == null || !_wordOrColon.hasMatch(before))) {
        String? shown;
        var stop = i;
        if (text.startsWith(':#{', i)) {
          final close = _closingBrace(text, i + 3);
          final closed = close >= 0 && close < end;
          stop = closed ? close + 1 : end;
          shown = ':#{${text.substring(i + 3, closed ? close : end).trim()}}';
        } else {
          if (_identifier.matchAsPrefix(text, i + 1)?[0] case final name?) {
            keyNames.add(name);
            stop = i + 1 + name.length;
            shown = ':$name';
          }
        }
        if (shown != null) {
          problems.add(
            'puts $shown in the name of a parameter, where a column goes: '
            'a parameter is a value (of a filter, limit, offset)',
          );
          literal.write(text.substring(i, stop));
          i = stop - 1;
          continue;
        }
      }
      literal.write(c);
    }
    flush();
    return segments;
  }

  // The value at [from]..[to] of [key]: its text, places and templates,
  // and the mistakes of its brackets and quotes.
  List<Object> _value(int from, int to, String key) {
    final value = text.substring(from, to);
    final segments = <Object>[];
    final literal = StringBuffer();
    void flush() {
      if (literal.isNotEmpty) {
        segments.add(literal.toString());
        literal.clear();
      }
    }

    final open = <int>[];
    var quoted = false;
    for (var i = from; i < to; i++) {
      final c = text[i];
      if (quoted) {
        literal.write(c);
        if (c == r'\' && i + 1 < to) {
          literal.write(text[++i]);
        } else if (c == '"') {
          quoted = false;
        }
        continue;
      }
      if (c == ':') {
        if (_place(i, from, to, key, inBrackets: open.isNotEmpty)
            case (final placeholder, final end)?) {
          flush();
          if (placeholder != null) {
            segments.add(placeholder);
          }
          i = end - 1;
          continue;
        }
      }
      if (c == '#' && i + 1 < to && text[i + 1] == '{') {
        flush();
        final (template, stop) = _template(i, to);
        if (template) {
          segments.add(const _EntityName());
        }
        i = stop - 1;
        continue;
      }
      literal.write(c);
      switch (c) {
        case '"' when open.isNotEmpty:
          quoted = true;
        case '(' || '{':
          open.add(i);
        case ')' || '}':
          final opening = c == ')' ? '(' : '{';
          if (open.isEmpty || text[open.last] != opening) {
            problems.add('closes a "$opening" that is not open: $key=$value');
          } else {
            open.removeLast();
          }
      }
    }
    if (quoted) {
      problems.add('leaves a quote open: $key=$value');
    }
    for (final bracket in open) {
      problems.add('leaves a "${text[bracket]}" open: $key=$value');
    }
    flush();
    return segments;
  }

  // The place at [at] (a `:`) of the value at [from]..[to] of [key], with
  // its end; `null` when the `:` is text, and no place (with the end of
  // the value) for an expression not closed. A `:#{...}` or a `:name` is
  // a place unless a letter, a digit or a `:` comes before it
  // (`section:sections`, `parent:#{#entityName}`, `10:30`, `::int`).
  (_Placeholder?, int)? _place(
    int at,
    int from,
    int to,
    String key, {
    required bool inBrackets,
  }) {
    final before = at == from ? null : text[at - 1];
    if (before != null && _wordOrColon.hasMatch(before)) {
      return null;
    }
    String? name;
    String? expression;
    final int end;
    if (text.startsWith(':#{', at)) {
      final close = _closingBrace(text, at + 3);
      if (close < 0 || close >= to) {
        problems.add('has an expression that is not closed: ${_excerpt(at)}');
        return (null, to);
      }
      expression = text.substring(at + 3, close).trim();
      end = close + 1;
    } else {
      name = _identifier.matchAsPrefix(text, at + 1)?[0];
      if (name == null) {
        return null;
      }
      end = at + 1 + name.length;
    }
    final after = end < to ? text[end] : null;
    final head = text.substring(from, at);
    final placeholder = _Placeholder(
      name: name,
      expression: expression,
      index: expression == null ? -1 : expressions.length,
      inBrackets: inBrackets,
      enclosed:
          (before == '(' && after == ')') || (before == '{' && after == '}'),
      afterIs:
          head.endsWith('is.') &&
          (head.length == 3 || '.(,'.contains(head[head.length - 4])),
      operand: switch (_operandOperator.firstMatch(head)?[1]) {
        'like' || 'ilike' => _Operand.likePattern,
        'match' || 'imatch' => _Operand.regularExpression,
        'fts' => _Operand.words,
        _ => _Operand.value,
      },
    );
    if (expression != null) {
      expressions.add(expression);
    }
    if (_namesColumns.contains(key.split('.').last)) {
      problems.add(
        'puts ${placeholder.shown} in $key, which names columns: a '
        'parameter is a value (of a filter, limit, offset)',
      );
    } else if (!_valueGoesAt(key, text.substring(from, to), at - from)) {
      problems.add(
        'puts ${placeholder.shown} where no value goes: an argument is the '
        'value after an operator (title=eq.:title) or after the wildcards '
        'of a like or a match (title=ilike.*:q*, title=imatch.^:q), an item '
        'of a list (id=in.(:ids)), or the limit or the offset',
      );
    }
    return (placeholder, end);
  }

  // The template at [at] (a `#{`) of a key or a value that ends at [to]:
  // whether it is `#{#entityName}`, and its end; any other is a mistake.
  (bool, int) _template(int at, int to) {
    final close = _closingBrace(text, at + 2);
    if (close < 0 || close >= to) {
      problems.add('has an expression that is not closed: ${_excerpt(at)}');
      return (false, to);
    }
    final expression = text.substring(at + 2, close).trim();
    if (expression == '#entityName') {
      return (true, close + 1);
    }
    problems.add(
      'has #{$expression}, which is not allowed in the text: only '
      '#{#entityName} is; to bind a value write :#{$expression}',
    );
    return (false, close + 1);
  }

  String _excerpt(int from) =>
      text.substring(from, from + 30 > text.length ? text.length : from + 30);
}

// Whether an argument may stand at [at] of [value], the value of the query
// parameter [key]: right after an operator (`eq.:title`,
// `fts(english).:words`), in a list (`in.(:a,:b)`, `cs.{:tags}`), or as the
// whole value of `limit` and `offset`.
bool _valueGoesAt(String key, String value, int at) {
  if (at == 0) {
    final last = key.split('.').last;
    return last == 'limit' || last == 'offset';
  }
  return switch (value[at - 1]) {
    '.' => _followsOperator(value, at - 1),
    '(' || '{' || ',' => _inList(value, at),
    '*' || '%' || '^' => _followsPatternText(value, at),
    _ => false,
  };
}

// Whether the text of [value] before its `.` at [dot] is an operator, with
// what it takes between brackets: `eq`, `not.in`, `fts(english)`.
bool _followsOperator(String value, int dot) =>
    _operatorBefore(value, dot) != null;

// The operator of [value] before its `.` at [dot], null for none.
String? _operatorBefore(String value, int dot) {
  var end = dot;
  if (end > 0 && value[end - 1] == ')') {
    final open = value.lastIndexOf('(', end - 1);
    if (open < 0) {
      return null;
    }
    end = open;
  }
  var start = end;
  while (start > 0 && _isLetter(value.codeUnitAt(start - 1))) {
    start--;
  }
  final operator = value.substring(start, end);
  return _operators.contains(operator) &&
          (start == 0 || '.(,'.contains(value[start - 1]))
      ? operator
      : null;
}

// Whether the place at [at] of [value] follows the wildcards of a LIKE
// pattern (`ilike.*:q*`, `like.%:q`) or the `^` of a regular expression
// (`imatch.^:prefix`) right after the operator: the text gives the
// pattern, the argument is data in it. Only in the value of a filter: in
// a group or a list the value is quoted, which a pattern around it would
// break (`or=(title.ilike.*"a"*)` is not read as a pattern).
bool _followsPatternText(String value, int at) {
  if (_openBrackets(value, at)?.isEmpty != true) {
    return false;
  }
  var start = at;
  while (start > 0 && '*%_^'.contains(value[start - 1])) {
    start--;
  }
  if (start == 0 || value[start - 1] != '.') {
    return false;
  }
  final pattern = value.substring(start, at);
  return switch (_operatorBefore(value, start - 1)) {
    'like' || 'ilike' => !pattern.contains('^'),
    'match' || 'imatch' => pattern == '^',
    _ => false,
  };
}

// The operator whose operand a place stands in, from the text of the value
// before the place: the operand itself (`ilike.`), after the pattern text
// the text gives it (`ilike.*`, `imatch.^`), or an item of its list
// (`ilike(any).{`, `like(all).{"a",`).
final _operandOperator = RegExp(
  r'(?:^|[.(,])(?:not\.)?(like|ilike|match|imatch|fts)(?:\([^)]*\))?\.'
  r'(?:[*%_^]*|[({][^)}]*)$',
);

// Whether the innermost bracket open at [at] of [value] is a list, one
// right after an operator: `in.(`, `cs.{`, `eq(any).{`.
bool _inList(String value, int at) {
  final open = _openBrackets(value, at);
  if (open == null || open.isEmpty) {
    return false;
  }
  final bracket = open.last;
  return bracket > 0 &&
      value[bracket - 1] == '.' &&
      _followsOperator(value, bracket - 1);
}

// The brackets of [value] open at [at], innermost last; null when [at] is
// inside an expression.
List<int>? _openBrackets(String value, int at) {
  final open = <int>[];
  var quoted = false;
  for (var i = 0; i < at; i++) {
    final c = value[i];
    if (quoted) {
      if (c == r'\') {
        i++;
      } else if (c == '"') {
        quoted = false;
      }
      continue;
    }
    if (value.startsWith(':#{', i) || value.startsWith('#{', i)) {
      final close = _closingBrace(value, i + (c == ':' ? 3 : 2));
      if (close < 0 || close >= at) {
        return null;
      }
      i = close;
      continue;
    }
    switch (c) {
      case '"' when open.isNotEmpty:
        quoted = true;
      case '(' || '{':
        open.add(i);
      case ')' || '}':
        if (open.isNotEmpty) {
          open.removeLast();
        }
    }
  }
  return open;
}

// The index of the `}` that closes the `{` before [start] of [text]; -1
// when there is none. Braces nest, and SpEL strings may hold braces.
int _closingBrace(String text, int start) {
  var depth = 1;
  var j = start;
  while (j < text.length) {
    final c = text[j];
    if (c == "'" || c == '"') {
      j = _endOfSpelString(text, j);
      continue;
    }
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) {
        return j;
      }
    }
    j++;
  }
  return -1;
}

// The end (exclusive) of the SpEL string that starts at [start]; a quote
// doubled inside is part of the string.
int _endOfSpelString(String text, int start) {
  final quote = text[start];
  var j = start + 1;
  while (j < text.length) {
    if (text[j] == quote) {
      if (j + 1 < text.length && text[j + 1] == quote) {
        j += 2;
        continue;
      }
      return j + 1;
    }
    j++;
  }
  return text.length;
}

// The variables the SpEL [expression] reads (`#book` gives `book`), and
// whether it reads the arguments as a whole (`#root`, `#this`, an index of
// the root such as `[0]`), out of its quoted strings.
({Set<String> variables, bool all}) _spelReads(String expression) {
  final variables = <String>{};
  var all = false;
  var i = 0;
  while (i < expression.length) {
    final c = expression[i];
    if (c == "'" || c == '"') {
      i = _endOfSpelString(expression, i);
      continue;
    }
    if (c == '#') {
      final match = _identifier.matchAsPrefix(expression, i + 1);
      if (match != null) {
        final name = match[0]!;
        if (name == 'root' || name == 'this') {
          all = true;
        } else {
          variables.add(name);
        }
        i = match.end;
        continue;
      }
    }
    if (c == '[') {
      var j = i - 1;
      while (j >= 0 && expression[j] == ' ') {
        j--;
      }
      if (j < 0 || !_indexed.hasMatch(expression[j])) {
        all = true;
      }
    }
    i++;
  }
  return (variables: variables, all: all);
}

// What an index (`[0]`) follows when it indexes a value, not the root.
final _indexed = RegExp(r'[A-Za-z0-9_)\]]');

bool _isLetter(int unit) =>
    (unit >= 0x41 && unit <= 0x5a) || (unit >= 0x61 && unit <= 0x7a);

/// The text of a `@PostgrestUpdate`, read once: a JSON object of columns
/// and their values, each JSON or the place of an argument (`:name`, a
/// SpEL expression `:#{...}`), or one parameter (`:patch`), the object
/// whose properties are the change.
///
/// It reads the text as the build checks it, with the same sentences.
///
/// ```dart
/// final change = PostgrestUpdateText.parse('{"done": true, "at": :at}');
/// change.columns; // [done, at]
/// change.bind({'at': now}, convert: (column, value) => value);
/// // {done: true, at: now}
/// ```
final class PostgrestUpdateText {
  PostgrestUpdateText._(
    this._values,
    this._problems,
    this.object,
    this.expressions,
  );

  /// Reads [text]; what is wrong with it is told by [problemsFor].
  factory PostgrestUpdateText.parse(String text) {
    final reader = _UpdateReader(text)..read();
    return PostgrestUpdateText._(
      reader.values,
      reader.problems,
      reader.object,
      List.unmodifiable(reader.expressions),
    );
  }

  // The value of each column, in the order of the text.
  final Map<String, _UpdateValue> _values;
  final List<String> _problems;

  /// The parameter whose object is the whole change (`:patch`); null for
  /// a JSON object of columns.
  final String? object;

  /// The SpEL of the `:#{...}` places, in the order of the text: the
  /// repository evaluates them after those of the `@PostgrestQuery`.
  final List<String> expressions;

  /// The columns the JSON object sets, in its order; empty for a whole
  /// object.
  List<String> get columns => _values.keys.toList(growable: false);

  /// The names of the method's parameters the text uses by `:name`.
  Set<String> get names => {
    ?object,
    for (final value in _values.values)
      if (value case _UpdateParameter(:final name)) name,
  };

  /// The ones of [parameters] (the method's, in order) the text uses: by
  /// `:name`, and in its expressions by `#name`, `#p0` or `#a0`; all of
  /// them when an expression reads the arguments as a whole.
  Set<String> usedOf(List<String> parameters) {
    final used = {...names};
    for (final expression in expressions) {
      final (:variables, :all) = _spelReads(expression);
      if (all) {
        return {...used, ...parameters};
      }
      for (final variable in variables) {
        final index = _argumentVariable.firstMatch(variable);
        if (index == null) {
          used.add(variable);
        } else if (int.parse(index[1]!) case final i
            when i < parameters.length) {
          used.add(parameters[i]);
        }
      }
    }
    return used;
  }

  /// What is wrong with the text for a method with [parameters], a
  /// sentence each after [where] (`Notes.unpin: @PostgrestUpdate`): its
  /// own mistakes and a `:name` that names no parameter. A parameter it
  /// leaves out is the `@PostgrestQuery`'s to tell
  /// ([PostgrestQueryText.problemsFor]).
  List<String> problemsFor(String where, List<String> parameters) {
    final known = parameters.isEmpty
        ? 'it has none'
        : 'its parameters: ${parameters.join(', ')}';
    return [
      for (final problem in _problems) '$where $problem',
      for (final name in names)
        if (!parameters.contains(name))
          '$where names :$name, which is no parameter of the method ($known)',
    ];
  }

  /// The JSON object of the change: each column with its value, a JSON
  /// value of the text as it is, an argument (by the names of the
  /// method's [arguments]) or the value of an expression (in the order of
  /// [expressions]) as [convert] writes it for its column.
  Map<String, Object?> bind(
    Map<String, Object?> arguments, {
    required Object? Function(String column, Object? value) convert,
    List<Object?> expressions = const [],
  }) => {
    for (final MapEntry(key: column, :value) in _values.entries)
      column: switch (value) {
        _UpdateLiteral(:final json) => json,
        _UpdateParameter(:final name) => convert(column, arguments[name]),
        _UpdateExpression(:final index) => convert(
          column,
          index < expressions.length ? expressions[index] : null,
        ),
      },
  };
}

// The value of a column in a `@PostgrestUpdate`.
sealed class _UpdateValue {
  const _UpdateValue();
}

// A JSON value written in the text, decoded.
final class _UpdateLiteral extends _UpdateValue {
  const _UpdateLiteral(this.json);

  final Object? json;
}

// The argument of a parameter: `:name`.
final class _UpdateParameter extends _UpdateValue {
  const _UpdateParameter(this.name);

  final String name;
}

// The value of the [index]-th expression of the text: `:#{...}`.
final class _UpdateExpression extends _UpdateValue {
  const _UpdateExpression(this.index);

  final int index;
}

// Reads the text of a `@PostgrestUpdate` into its columns and values, or
// its one parameter, and its mistakes.
final class _UpdateReader {
  _UpdateReader(this.text);

  final String text;
  final values = <String, _UpdateValue>{};
  final problems = <String>[];
  final expressions = <String>[];
  String? object;
  var _at = 0;

  void read() {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      problems.add(
        'has no text: write the columns and their values, '
        '{"done": true}, or one parameter, :patch',
      );
      return;
    }
    if (trimmed.startsWith(':#{')) {
      problems.add(
        'is one expression: a whole object is one parameter (:patch), and '
        'an expression is the value of a column, {"column": :#{...}}',
      );
      return;
    }
    if (trimmed.startsWith(':')) {
      final name = _identifier.matchAsPrefix(trimmed, 1)?[0];
      if (name == null || name.length != trimmed.length - 1) {
        problems.add(
          'is no JSON object and no parameter: write {"column": value}, or '
          ':patch for a whole object (a whole object and single values do '
          'not mix)',
        );
        return;
      }
      object = name;
      return;
    }
    _at = text.indexOf(trimmed[0]);
    if (text[_at] != '{') {
      problems.add(
        'is no JSON object and no parameter: write {"column": value}, or '
        ':patch for a whole object',
      );
      return;
    }
    _at++;
    _object();
  }

  void _object() {
    _space();
    if (_peek('}')) {
      _at++;
      _end();
      problems.add('sets no column: write {"column": value}');
      return;
    }
    while (true) {
      _space();
      if (!_peek('"')) {
        problems.add(
          'has a key that is no JSON string at "${_excerpt(_at)}": write '
          '"column"',
        );
        return;
      }
      final keyEnd = _stringEnd(_at);
      if (keyEnd < 0) {
        problems.add('leaves a quote open: ${_excerpt(_at)}');
        return;
      }
      final column = _decoded(text.substring(_at, keyEnd)) as String?;
      _at = keyEnd;
      _space();
      if (!_peek(':')) {
        problems.add(
          'has no ":" after the key "$column": write "$column": value',
        );
        return;
      }
      _at++;
      _space();
      final value = _value(column ?? '');
      if (value == null) {
        return;
      }
      if (column != null) {
        if (values.containsKey(column)) {
          problems.add('sets the column $column twice');
        }
        values[column] = value;
      }
      _space();
      if (_peek(',')) {
        _at++;
        continue;
      }
      if (_peek('}')) {
        _at++;
        _end();
        return;
      }
      problems.add(
        'cannot be read at "${_excerpt(_at)}": a "," or the closing "}" '
        'goes after a value',
      );
      return;
    }
  }

  // The value of [column] at the cursor, the cursor after it; null after
  // a problem.
  _UpdateValue? _value(String column) {
    if (text.startsWith(':#{', _at)) {
      final close = _closingBrace(text, _at + 3);
      if (close < 0) {
        problems.add('has an expression that is not closed: ${_excerpt(_at)}');
        return null;
      }
      expressions.add(text.substring(_at + 3, close).trim());
      _at = close + 1;
      return _UpdateExpression(expressions.length - 1);
    }
    if (_peek(':')) {
      final name = _identifier.matchAsPrefix(text, _at + 1)?[0];
      if (name == null) {
        problems.add(
          'has the value of $column at "${_excerpt(_at)}", which is no JSON, '
          'no :name and no :#{...}',
        );
        return null;
      }
      _at += 1 + name.length;
      return _UpdateParameter(name);
    }
    final end = _jsonEnd(_at);
    final literal = text.substring(_at, end).trim();
    final json = _decoded(literal);
    if (literal.isEmpty || (json == null && literal != 'null')) {
      problems.add(
        'has the value ${literal.isEmpty ? '(none)' : literal} of $column, '
        'which is no JSON: write a JSON value, :name or :#{...} (the place '
        'of an argument is the whole value of a column)',
      );
      return null;
    }
    _at = end;
    return _UpdateLiteral(json);
  }

  void _end() {
    _space();
    if (_at < text.length) {
      problems.add('has text after its closing "}": ${_excerpt(_at)}');
    }
  }

  // The end of the JSON value at [from]: the first `,` or `}` outside its
  // strings and brackets.
  int _jsonEnd(int from) {
    var depth = 0;
    var i = from;
    while (i < text.length) {
      final c = text[i];
      if (c == '"') {
        final end = _stringEnd(i);
        if (end < 0) {
          return text.length;
        }
        i = end;
        continue;
      }
      if (c == '{' || c == '[') {
        depth++;
      } else if (c == '}' || c == ']') {
        if (depth == 0) {
          return i;
        }
        depth--;
      } else if (c == ',' && depth == 0) {
        return i;
      }
      i++;
    }
    return i;
  }

  // The end (exclusive) of the JSON string that starts at [from]; -1 when
  // it is not closed.
  int _stringEnd(int from) {
    for (var i = from + 1; i < text.length; i++) {
      final c = text[i];
      if (c == r'\') {
        i++;
      } else if (c == '"') {
        return i + 1;
      }
    }
    return -1;
  }

  static Object? _decoded(String json) {
    try {
      return jsonDecode(json);
    } on FormatException {
      return null;
    }
  }

  bool _peek(String c) => _at < text.length && text[_at] == c;

  void _space() {
    while (_at < text.length && ' \t\r\n'.contains(text[_at])) {
      _at++;
    }
  }

  String _excerpt(int from) =>
      text.substring(from, from + 30 > text.length ? text.length : from + 30);
}
