// The text of a `@PostgrestQuery`, read once with the place of each of its
// pieces.
//
// The build checks it: the Supabase part reads its own mistakes and the
// method's parameters ([PostgrestQuerySource.problemsFor]), the data part
// its expressions and the columns the migrations have
// ([postgrestSchemaProblems]). The language server colours it, goes from a
// column to its field and reports the same problems while one types. The
// Supabase starter's `PostgrestQueryText` reads the text again at run time
// with the same rules and the same sentences (the generator does not import
// the starter, nor the starter the generator).

import 'package:spring_core_dart_generator/src/core/builder/closest_name.dart';
import 'package:spring_core_dart_generator/src/data/data_schema.dart';

/// What a piece of a `@PostgrestQuery` text is, for the editor's colours.
enum PostgrestTokenKind {
  /// A query parameter of the REST API's own: `select`, `order`, `limit`,
  /// `offset`, `or`, `and`.
  parameter,

  /// A column of a table: selected, filtered or ordered by.
  column,

  /// An embedded resource: a table or a view reached through a foreign key.
  resource,

  /// The name `select` gives a column or a resource (`alias:`).
  alias,

  /// What follows a `!`: the foreign key, the column or the join that
  /// picks the relationship (`!section_id`, `!inner`).
  hint,

  /// An operator (`eq`, `in`, `is`), and `not`, `and`, `or` in a filter.
  operator,

  /// What an operator takes between brackets: `any`, `all`, the language
  /// of a full-text search.
  modifier,

  /// A word of the API: `asc`, `desc`, `nullsfirst`, `nullslast`, and
  /// `null`, `true`, `false`, `unknown` after `is`.
  keyword,

  /// An aggregate: `count()`, `sum()`.
  function,

  /// The type after `::`.
  cast,

  /// A JSON path: `->`, `->>` and the key after it.
  jsonPath,

  /// A value written in the text.
  value,

  /// A value in quotes, in a list or a logical group.
  string,

  /// A number: the value of `limit` and `offset`.
  number,

  /// The place of a parameter of the method: `:title`.
  placeholder,

  /// The place of a SpEL expression: `:#{#book.title}`.
  expression,

  /// The table of the repository's entity: `#{#entityName}`.
  template,

  /// What separates and groups: `&`, `=`, `.`, `,`, brackets, `:`, `!`,
  /// `*`, `...`.
  punctuation,
}

/// A piece of the text: what it is and where.
final class PostgrestToken {
  /// The piece [kind] from [start] to [end] (exclusive) of the text.
  const PostgrestToken(this.kind, this.start, this.end);

  /// What it is.
  final PostgrestTokenKind kind;

  /// Where it starts in the text.
  final int start;

  /// Where it ends in the text (exclusive).
  final int end;

  @override
  String toString() => '${kind.name}($start, $end)';
}

/// The place of an argument in the text: a parameter of the method
/// (`:title`) or a SpEL expression (`:#{#book.title}`).
final class PostgrestPlaceholder {
  /// The place from [start] to [end] of the parameter [name], or of the
  /// [expression] whose text starts at [expressionStart].
  const PostgrestPlaceholder(
    this.start,
    this.end, {
    this.name,
    this.expression,
    this.expressionStart = -1,
  });

  /// Where the `:` is.
  final int start;

  /// Where the place ends (exclusive).
  final int end;

  /// The name of the method's parameter, for `:name`; `null` for an
  /// expression.
  final String? name;

  /// The SpEL, trimmed, for `:#{...}`; `null` for a parameter.
  final String? expression;

  /// Where the text of the expression starts (after `:#{`); -1 for a
  /// parameter.
  final int expressionStart;

  /// The place as the text writes it: `:title`, `:#{#book.title}`.
  String get shown => name != null ? ':$name' : ':#{$expression}';
}

/// What the text does with a column.
enum PostgrestColumnUse {
  /// Reads it (`select`).
  selected,

  /// Compares it (a filter, a condition of `or` / `and`).
  filtered,

  /// Orders by it (`order`).
  ordered,
}

/// A column the text names.
final class PostgrestColumn {
  /// The column [name] from [start] to [end] of the text, of the resource
  /// at [path], used as [use].
  const PostgrestColumn(
    this.name,
    this.start,
    this.end, {
    required this.path,
    required this.use,
  });

  /// The column, without quotes.
  final String name;

  /// Where it starts in the text.
  final int start;

  /// Where it ends in the text (exclusive).
  final int end;

  /// The embedded resources it is a column of, by the labels `select`
  /// gives them ([PostgrestResource.label]), outermost first; empty for the
  /// table of the repository's entity.
  final List<String> path;

  /// What the text does with it.
  final PostgrestColumnUse use;
}

/// A resource `select` embeds: a table or a view reached through a
/// foreign key (`section:sections!section_id(name)`).
final class PostgrestResource {
  /// The resource [name] from [start] to [end] of the text, embedded in the
  /// resource at [path], with its [alias] and [hints].
  const PostgrestResource(
    this.name,
    this.start,
    this.end, {
    required this.path,
    this.alias,
    this.hints = const [],
  });

  /// The table, the view, the foreign key column or the function it names;
  /// [entityNameTemplate] for the table of the repository's entity.
  final String name;

  /// Where its name starts in the text.
  final int start;

  /// Where its name ends in the text (exclusive).
  final int end;

  /// The resources it is embedded in, by their labels, outermost first.
  final List<String> path;

  /// The name `select` gives it, or `null`.
  final String? alias;

  /// What follows its `!`s.
  final List<String> hints;

  /// The name the rest of the text knows it by: its alias, else its name.
  String get label => alias ?? name;
}

/// A mistake of the text and where it is.
final class PostgrestProblem {
  /// The [message] about the text from [start] to [end].
  const PostgrestProblem(this.message, this.start, this.end);

  /// What is wrong, a sentence that follows the name of the method
  /// (`Notes.byTag: @PostgrestQuery leaves a "(" open: ...`).
  final String message;

  /// Where the mistake starts in the text.
  final int start;

  /// Where it ends in the text (exclusive).
  final int end;

  @override
  String toString() => message;
}

/// How the text writes the table of the repository's entity.
const entityNameTemplate = '#{#entityName}';

/// The operators of the REST API.
const postgrestOperators = {
  'eq', 'neq', 'gt', 'gte', 'lt', 'lte', 'like', 'ilike', 'match', 'imatch',
  'in', 'is', 'isdistinct', 'fts', 'plfts', 'phfts', 'wfts', 'cs', 'cd',
  'ov', 'sl', 'sr', 'nxr', 'nxl', 'adj', //
};

const _aggregates = {'count', 'sum', 'avg', 'max', 'min'};
const _isValues = {'null', 'not_null', 'true', 'false', 'unknown'};
const _orderWords = {'asc', 'desc', 'nullsfirst', 'nullslast'};

// The parameters given once: twice would leave the API to pick one.
const _once = {'select', 'order', 'limit', 'offset'};

// The parameters whose values name columns, not data (also those of an
// embedded resource: `lines.order`).
const _namesColumns = {'select', 'order'};

final _identifier = RegExp('[A-Za-z_][A-Za-z0-9_]*');

// A character after which a `:` is text: an alias (`section:sections`), a
// time (`10:30`), a cast (`::int`).
final _wordOrColon = RegExp('[A-Za-z0-9_:]');

/// A `@PostgrestQuery` text read once: its pieces, the places of the
/// method's arguments, the columns and resources it names, its mistakes.
///
/// ```dart
/// final source = PostgrestQuerySource.parse(
///   'select=id,title&tag=eq.:tag&order=title.asc',
/// );
/// source.names; // {tag}
/// source.columns.map((c) => c.name); // (id, title, tag, title)
/// source.problemsFor('Notes.byTag: @PostgrestQuery', ['tag']); // []
/// ```
final class PostgrestQuerySource {
  PostgrestQuerySource._(
    this.text,
    this.tokens,
    this.placeholders,
    this.columns,
    this.resources,
    this.problems,
    this._keyNames,
    this.keys,
  );

  /// Reads [text]; what is wrong with it is in [problems].
  factory PostgrestQuerySource.parse(String text) =>
      (_Reader(text)..read()).source();

  /// The text.
  final String text;

  /// Its pieces, in the order of the text; they do not overlap.
  final List<PostgrestToken> tokens;

  /// The places of the method's arguments, in the order of the text.
  final List<PostgrestPlaceholder> placeholders;

  /// The columns it names, in the order of the text.
  final List<PostgrestColumn> columns;

  /// The resources `select` embeds, in the order of the text.
  final List<PostgrestResource> resources;

  /// Its own mistakes: a bracket or a quote left open, a parameter without
  /// a value, an argument where no value goes, an expression not closed.
  final List<PostgrestProblem> problems;

  // The `:name`s written in the names of query parameters (a mistake of
  // its own): not ones the text leaves out.
  final Set<String> _keyNames;

  /// The names of the query parameters, in the order of the text: `select`,
  /// `order`, the columns of the filters (`title`, `settings->>theme`), the
  /// logical groups (`or`), those of an embedded resource
  /// (`lines.order`).
  final List<String> keys;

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

  /// The SpEL of the `:#{...}` places, in the order of the text: what the
  /// build compiles and the starter evaluates at each call.
  List<String> get expressions => [
    for (final placeholder in placeholders) ?placeholder.expression,
  ];

  /// The names of the `:name` places, in the order of the text.
  Set<String> get names => {
    for (final placeholder in placeholders) ?placeholder.name,
  };

  /// The ones of [parameters] (the method's, in order) the text uses: by
  /// `:name`, and in its expressions by `#name`, `#p0` or `#a0`; all of
  /// them when an expression reads the arguments as a whole (`#root`,
  /// `[0]`).
  Set<String> usedOf(List<String> parameters) {
    final used = {...names, ..._keyNames};
    for (final expression in expressions) {
      final (:variables, :all) = spelReads(expression);
      if (all) {
        return {...used, ...parameters};
      }
      for (final variable in variables) {
        final index = RegExp(r'^[pa](\d+)$').firstMatch(variable);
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
      for (final problem in problems) '$where ${problem.message}',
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
}

/// The variables the SpEL [expression] reads (`#book` gives `book`), and
/// whether it reads the arguments as a whole (`#root`, `#this`, an index
/// of the root such as `[0]`), out of its quoted strings.
({Set<String> variables, bool all}) spelReads(String expression) {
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
      if (j < 0 || !RegExp(r'[A-Za-z0-9_)\]]').hasMatch(expression[j])) {
        all = true;
      }
    }
    i++;
  }
  return (variables: variables, all: all);
}

/// Whether an argument may stand at [at] of [value], the value of the
/// query parameter [key]: right after an operator (`eq.:title`,
/// `fts(english).:words`), in a list (`in.(:a,:b)`, `cs.{:tags}`), or as
/// the whole value of `limit` and `offset`. Anywhere else it would be
/// syntax: an operator (`title=:x`), a condition of a group (`or=(:x)`).
bool postgrestValueGoesAt(String key, String value, int at) {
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

/// What [source] names that [schema] does not have, on the repository's
/// [table]: a column a table lacks (`titel`, with the close one), a
/// resource no migration creates.
///
/// A table the migrations create is known whole: any other column is a
/// mistake. A table known only from the entities may have more columns
/// than they map, so only a name close to one of theirs is (a typo, as
/// `@Query` reports it). A function the migrations create is a column of
/// any table (PostgREST's computed fields). Nothing is reported when the
/// schema cannot tell: a migration it cannot read, a resource it cannot
/// follow.
List<PostgrestProblem> postgrestSchemaProblems(
  PostgrestQuerySource source,
  DataSchema schema,
  String table,
) {
  if (!schema.reliable || schema.unknownTables) {
    return const [];
  }
  final root = schema.table(table);
  if (root == null) {
    return const [];
  }
  SchemaTable? tableAt(List<String> path) {
    var current = root;
    final parents = <String>[];
    for (final label in path) {
      final resource = source.resources
          .where((r) => r.label == label && _samePath(r.path, parents))
          .firstOrNull;
      final next = switch (resource?.name) {
        null => null,
        entityNameTemplate => root,
        final name => schema.table(name),
      };
      if (next == null) {
        return null;
      }
      current = next;
      parents.add(label);
    }
    return current;
  }

  final created = schema.tableNames.any(
    (name) => schema.table(name)!.declared,
  );
  final problems = <PostgrestProblem>[];
  for (final resource in source.resources) {
    final parent = tableAt(resource.path);
    if (!created ||
        parent == null ||
        resource.name == entityNameTemplate ||
        schema.table(resource.name) != null ||
        schema.hasFunction(resource.name) ||
        parent.hasColumn(resource.name)) {
      continue;
    }
    final near = closestName(resource.name, schema.tableNames);
    problems.add(
      PostgrestProblem(
        'embeds ${resource.name}, which is no table or view the migrations '
        'create${near == null ? '' : "; did you mean '$near'?"}',
        resource.start,
        resource.end,
      ),
    );
  }
  for (final column in source.columns) {
    final owner = tableAt(column.path);
    if (owner == null ||
        owner.hasColumn(column.name) ||
        schema.hasFunction(column.name)) {
      continue;
    }
    final near = closestName(column.name, owner.columns);
    if (near == null && !(owner.declared && owner.complete)) {
      continue;
    }
    problems.add(
      PostgrestProblem(
        'names the column ${column.name}, which ${owner.name} does not '
        "have${near == null ? '' : "; did you mean '$near'?"}",
        column.start,
        column.end,
      ),
    );
  }
  return problems;
}

bool _samePath(List<String> a, List<String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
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
  return postgrestOperators.contains(operator) &&
          (start == 0 || '.(,'.contains(value[start - 1]))
      ? operator
      : null;
}

// Whether the place at [at] of [value] follows the wildcards of a LIKE
// pattern (`ilike.*:q*`, `like.%:q`) or the `^` of a regular expression
// (`imatch.^:prefix`) right after the operator: the text gives the
// pattern, the argument is data in it (the starter escapes it). Only in
// the value of a filter: in a group or a list the value is quoted, which
// a pattern around it would break.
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
      final close = closingBrace(value, i + (c == ':' ? 3 : 2));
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

/// The index of the `}` that closes the `{` before [start] of [text]; -1
/// when there is none. Braces nest, and SpEL strings may hold braces.
int closingBrace(String text, int start) {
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

bool _isLetter(int unit) =>
    (unit >= 0x41 && unit <= 0x5a) || (unit >= 0x61 && unit <= 0x7a);

bool _isNameChar(int unit) =>
    _isLetter(unit) ||
    (unit >= 0x30 && unit <= 0x39) ||
    unit == 0x5f ||
    unit == 0x24;

final class _Reader {
  _Reader(this.text);

  final String text;
  final _tokens = <PostgrestToken>[];
  final _placeholders = <PostgrestPlaceholder>[];
  final _columns = <PostgrestColumn>[];
  final _resources = <PostgrestResource>[];
  final _problems = <PostgrestProblem>[];
  final _keyNames = <String>{};
  final _keys = <String>[];

  // The places and templates by where they start: where each ends. The
  // reading of the structure steps over them.
  final _opaque = <int, int>{};
  final _templates = <int>{};

  PostgrestQuerySource source() {
    _tokens.sort((a, b) => a.start.compareTo(b.start));
    return PostgrestQuerySource._(
      text,
      List.unmodifiable(_tokens),
      List.unmodifiable(_placeholders),
      List.unmodifiable(_columns),
      List.unmodifiable(_resources),
      List.unmodifiable(_problems),
      _keyNames,
      List.unmodifiable(_keys),
    );
  }

  void _token(PostgrestTokenKind kind, int start, int end) {
    if (end > start) {
      _tokens.add(PostgrestToken(kind, start, end));
    }
  }

  // A token of [kind] over [start]..[end], around the places and templates
  // in it, which have tokens of their own.
  void _around(PostgrestTokenKind kind, int start, int end) {
    var from = start;
    for (var i = start; i < end; i++) {
      if (_opaque[i] case final stop?) {
        _token(kind, from, i);
        from = stop;
        i = stop - 1;
      }
    }
    _token(kind, from, end);
  }

  void _problem(String message, int start, int end) =>
      _problems.add(PostgrestProblem(message, start, end));

  void read() {
    final begin = text.startsWith('?') ? 1 : 0;
    _token(PostgrestTokenKind.punctuation, 0, begin);
    if (text.substring(begin).trim().isEmpty) {
      _problem(
        'has no text: write the query parameters of the REST API, '
        'select=*&title=eq.:title',
        0,
        text.length,
      );
      return;
    }
    final given = <String>{};
    for (final (index, (from, to)) in _pairs(begin).indexed) {
      if (index > 0) {
        _token(PostgrestTokenKind.punctuation, from - 1, from);
      }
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
        final close = closingBrace(text, i + (c == ':' ? 3 : 2));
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
      _problem(
        'has an empty parameter: two & in a row, or one at an end',
        from,
        to,
      );
      return;
    }
    final equals = pair.indexOf('=');
    if (equals < 0) {
      _problem(
        'has the parameter "$pair" without a value: $pair=...',
        from,
        to,
      );
      return;
    }
    if (equals == 0) {
      _problem('has a value without a name: "$pair"', from, to);
      return;
    }
    final key = pair.substring(0, equals);
    final keyEnd = from + equals;
    _keys.add(key);
    if (_once.contains(key) && !given.add(key)) {
      _problem('gives $key twice', from, keyEnd);
    }
    _token(PostgrestTokenKind.punctuation, keyEnd, keyEnd + 1);
    _keyMarks(from, keyEnd);
    _valueMarks(keyEnd + 1, to, key);
    _structure(from, keyEnd, to, key);
  }

  // The places and templates in the key at [from]..[end]: a place there
  // is a mistake, the key names a column.
  void _keyMarks(int from, int end) {
    for (var i = from; i < end; i++) {
      final c = text[i];
      if (c == '#' && i + 1 < end && text[i + 1] == '{') {
        i = _template(i, end) - 1;
        continue;
      }
      if (c != ':') {
        continue;
      }
      final before = i == from ? null : text[i - 1];
      if (before != null && _wordOrColon.hasMatch(before)) {
        continue;
      }
      final String shown;
      final int stop;
      if (text.startsWith(':#{', i)) {
        final close = closingBrace(text, i + 3);
        final closed = close >= 0 && close < end;
        stop = closed ? close + 1 : end;
        shown = ':#{${text.substring(i + 3, closed ? close : end).trim()}}';
      } else {
        final name = _identifier.matchAsPrefix(text, i + 1)?[0];
        if (name == null) {
          continue;
        }
        _keyNames.add(name);
        stop = i + 1 + name.length;
        shown = ':$name';
      }
      _opaque[i] = stop;
      _token(
        shown.startsWith(':#{')
            ? PostgrestTokenKind.expression
            : PostgrestTokenKind.placeholder,
        i,
        stop,
      );
      _problem(
        'puts $shown in the name of a parameter, where a column goes: a '
        'parameter is a value (of a filter, limit, offset)',
        i,
        stop,
      );
      i = stop - 1;
    }
  }

  // The places and templates in the value at [from]..[to] of [key], and
  // its brackets and quotes: what the starter reads at run time.
  void _valueMarks(int from, int to, String key) {
    final value = text.substring(from, to);
    final open = <int>[];
    var quoted = false;
    for (var i = from; i < to; i++) {
      final c = text[i];
      if (quoted) {
        if (c == r'\' && i + 1 < to) {
          i++;
        } else if (c == '"') {
          quoted = false;
        }
        continue;
      }
      if (c == ':') {
        if (_place(i, from, to, key) case final end?) {
          i = end - 1;
          continue;
        }
      }
      if (c == '#' && i + 1 < to && text[i + 1] == '{') {
        i = _template(i, to) - 1;
        continue;
      }
      switch (c) {
        case '"' when open.isNotEmpty:
          quoted = true;
        case '(' || '{':
          open.add(i);
        case ')' || '}':
          final opening = c == ')' ? '(' : '{';
          if (open.isEmpty || text[open.last] != opening) {
            _problem(
              'closes a "$opening" that is not open: $key=$value',
              i,
              i + 1,
            );
          } else {
            open.removeLast();
          }
      }
    }
    if (quoted) {
      _problem('leaves a quote open: $key=$value', from, to);
    }
    for (final bracket in open) {
      _problem(
        'leaves a "${text[bracket]}" open: $key=$value',
        bracket,
        bracket + 1,
      );
    }
  }

  // The place at [at] (a `:`) of the value at [from]..[to] of [key]: its
  // end, or `null` when the `:` is text. A `:#{...}` or a `:name` is a
  // place unless a letter, a digit or a `:` comes before it
  // (`section:sections`, `parent:#{#entityName}`, `10:30`, `::int`).
  int? _place(int at, int from, int to, String key) {
    final before = at == from ? null : text[at - 1];
    if (before != null && _wordOrColon.hasMatch(before)) {
      return null;
    }
    final PostgrestPlaceholder found;
    if (text.startsWith(':#{', at)) {
      final close = closingBrace(text, at + 3);
      if (close < 0 || close >= to) {
        _problem(
          'has an expression that is not closed: ${_excerpt(at)}',
          at,
          to,
        );
        _opaque[at] = to;
        return to;
      }
      found = PostgrestPlaceholder(
        at,
        close + 1,
        expression: text.substring(at + 3, close).trim(),
        expressionStart: at + 3,
      );
    } else {
      final name = _identifier.matchAsPrefix(text, at + 1)?[0];
      if (name == null) {
        return null;
      }
      found = PostgrestPlaceholder(at, at + 1 + name.length, name: name);
    }
    _placeholders.add(found);
    _opaque[at] = found.end;
    _token(
      found.name == null
          ? PostgrestTokenKind.expression
          : PostgrestTokenKind.placeholder,
      at,
      found.end,
    );
    if (_namesColumns.contains(key.split('.').last)) {
      _problem(
        'puts ${found.shown} in $key, which names columns: a parameter is '
        'a value (of a filter, limit, offset)',
        at,
        found.end,
      );
    } else if (!postgrestValueGoesAt(
      key,
      text.substring(from, to),
      at - from,
    )) {
      _problem(
        'puts ${found.shown} where no value goes: an argument is the value '
        'after an operator (title=eq.:title) or after the wildcards of a '
        'like or a match (title=ilike.*:q*, title=imatch.^:q), an item of a '
        'list (id=in.(:ids)), or the limit or the offset',
        at,
        found.end,
      );
    }
    return found.end;
  }

  // The template at [at] (a `#{`): `#{#entityName}`, any other a mistake.
  int _template(int at, int to) {
    final close = closingBrace(text, at + 2);
    if (close < 0 || close >= to) {
      _problem('has an expression that is not closed: ${_excerpt(at)}', at, to);
      _opaque[at] = to;
      return to;
    }
    final expression = text.substring(at + 2, close).trim();
    if (expression == '#entityName') {
      _templates.add(at);
      _token(PostgrestTokenKind.template, at, close + 1);
    } else {
      _problem(
        'has #{$expression}, which is not allowed in the text: only '
        '#{#entityName} is; to bind a value write :#{$expression}',
        at,
        close + 1,
      );
    }
    _opaque[at] = close + 1;
    return close + 1;
  }

  String _excerpt(int from) =>
      text.substring(from, from + 30 > text.length ? text.length : from + 30);

  // ------------------------------------------------------------ structure

  // The pieces of the parameter whose key is [from]..[keyEnd] and value
  // [keyEnd + 1]..[to].
  void _structure(int from, int keyEnd, int to, String key) {
    final valueStart = keyEnd + 1;
    if (key == 'select') {
      _token(PostgrestTokenKind.parameter, from, keyEnd);
      _select(valueStart, to, const []);
      return;
    }
    if (key == 'on_conflict' || key == 'columns') {
      _token(PostgrestTokenKind.parameter, from, keyEnd);
      return;
    }
    final segments = key.split('.');
    final last = segments.last;
    final negated =
        (last == 'or' || last == 'and') &&
        segments.length > 1 &&
        segments[segments.length - 2] == 'not';
    final reserved = const {
      'order',
      'limit',
      'offset',
      'or',
      'and',
    }.contains(last);
    if (!reserved) {
      final (column, path) = _filterKey(from, keyEnd);
      _filterValue(valueStart, to, column, path);
      return;
    }
    final path = <String>[];
    var i = from;
    final count = segments.length - 1 - (negated ? 1 : 0);
    for (final segment in segments.take(count)) {
      if (!_templates.contains(i)) {
        _token(PostgrestTokenKind.resource, i, i + segment.length);
      }
      path.add(_templates.contains(i) ? entityNameTemplate : segment);
      _token(
        PostgrestTokenKind.punctuation,
        i + segment.length,
        i + segment.length + 1,
      );
      i += segment.length + 1;
    }
    if (negated) {
      _token(PostgrestTokenKind.operator, i, i + 3);
      _token(PostgrestTokenKind.punctuation, i + 3, i + 4);
      i += 4;
    }
    _token(PostgrestTokenKind.parameter, i, keyEnd);
    switch (last) {
      case 'order':
        _order(valueStart, to, path);
      case 'limit' || 'offset':
        _window(valueStart, to, key);
      default:
        _logic(valueStart, to, path);
    }
  }

  // The key of a filter: `title`, `lines.quantity`, `data->>color`.
  (String, List<String>) _filterKey(int from, int end) {
    final path = <String>[];
    var i = from;
    while (true) {
      final nameEnd = _opaque[i] ?? _nameEnd(i, end);
      final pathEnd = _jsonPathEnd(nameEnd, end);
      if (nameEnd > i && pathEnd < end && text[pathEnd] == '.') {
        if (!_templates.contains(i)) {
          _token(PostgrestTokenKind.resource, i, nameEnd);
        }
        path.add(
          _templates.contains(i)
              ? entityNameTemplate
              : _unquote(text.substring(i, nameEnd)),
        );
        _token(PostgrestTokenKind.punctuation, pathEnd, pathEnd + 1);
        i = pathEnd + 1;
        continue;
      }
      if (nameEnd == i || _opaque.containsKey(i)) {
        return ('', path);
      }
      final name = _unquote(text.substring(i, nameEnd));
      _token(PostgrestTokenKind.column, i, nameEnd);
      _columns.add(
        PostgrestColumn(
          name,
          i,
          nameEnd,
          path: List.unmodifiable(path),
          use: PostgrestColumnUse.filtered,
        ),
      );
      _jsonPath(nameEnd, end);
      return (name, path);
    }
  }

  // The value of a filter: `[not.]operator[(modifier)].operand`.
  void _filterValue(int from, int to, String column, List<String> path) {
    var i = from;
    if (i >= to) {
      _problem(
        'gives the filter $column no value: write $column=eq.<value>',
        from,
        to,
      );
      return;
    }
    if (_opaque.containsKey(i)) {
      // A place where the operator goes: a mistake already.
      _around(PostgrestTokenKind.value, i, to);
      return;
    }
    if (text.startsWith('not.', i)) {
      _token(PostgrestTokenKind.operator, i, i + 3);
      _token(PostgrestTokenKind.punctuation, i + 3, i + 4);
      i += 4;
    }
    final wordEnd = _letters(i, to);
    final word = text.substring(i, wordEnd);
    final followed = wordEnd < to && '.('.contains(text[wordEnd]);
    if (word.isEmpty || !followed) {
      if (postgrestOperators.contains(word)) {
        _token(PostgrestTokenKind.operator, i, wordEnd);
        _problem(
          'gives $column the operator $word and no value: write '
          '$column=$word.<value>',
          from,
          to,
        );
      } else if (!_opaque.containsKey(i)) {
        final value = text.substring(from, to);
        _around(PostgrestTokenKind.value, from, to);
        _problem(
          'gives $column the value "$value" without an operator: write '
          '$column=eq.$value',
          from,
          to,
        );
      }
      return;
    }
    if (!postgrestOperators.contains(word)) {
      // A word close to an operator is a typo; another may be an operator
      // of a later version of the API.
      final near = closestName(word, postgrestOperators);
      if (near != null) {
        _problem(
          'uses the operator $word, which the REST API does not have: did '
          'you mean $near?',
          i,
          wordEnd,
        );
      }
    }
    _token(PostgrestTokenKind.operator, i, wordEnd);
    i = wordEnd;
    if (i < to && text[i] == '(') {
      final close = _closing(i, to);
      _token(PostgrestTokenKind.punctuation, i, i + 1);
      _token(PostgrestTokenKind.modifier, i + 1, close < 0 ? to : close);
      if (close < 0) {
        return;
      }
      _token(PostgrestTokenKind.punctuation, close, close + 1);
      i = close + 1;
    }
    if (i < to && text[i] == '.') {
      _token(PostgrestTokenKind.punctuation, i, i + 1);
      i++;
    }
    _operand(i, to, word);
  }

  // What an operator compares with: a value, a list, a place.
  void _operand(int i, int to, String operator) {
    if (i >= to) {
      return;
    }
    if (_opaque[i] case final end?) {
      _around(PostgrestTokenKind.value, end, to);
      return;
    }
    final c = text[i];
    if (c == '(' || c == '{') {
      final close = _closing(i, to);
      final inner = close < 0 ? to : close;
      _token(PostgrestTokenKind.punctuation, i, i + 1);
      for (final (start, end) in _items(i + 1, inner)) {
        final s = _skipSpaces(start, end);
        if (s < end && !_opaque.containsKey(s)) {
          _around(
            text[s] == '"'
                ? PostgrestTokenKind.string
                : PostgrestTokenKind.value,
            s,
            end,
          );
        }
      }
      if (close >= 0) {
        _token(PostgrestTokenKind.punctuation, close, close + 1);
        _around(PostgrestTokenKind.value, close + 1, to);
      }
      return;
    }
    if (operator == 'is' && _isValues.contains(text.substring(i, to))) {
      _token(PostgrestTokenKind.keyword, i, to);
      return;
    }
    _around(
      c == '"' ? PostgrestTokenKind.string : PostgrestTokenKind.value,
      i,
      to,
    );
  }

  // `select`: columns, aliases, casts, JSON paths, aggregates, embedded
  // resources with their own columns.
  void _select(int from, int to, List<String> path) {
    for (final (start, end) in _items(from, to)) {
      _selectItem(start, end, path);
    }
  }

  void _selectItem(int start, int end, List<String> path) {
    var i = _skipSpaces(start, end);
    if (i >= end || (_opaque.containsKey(i) && !_templates.contains(i))) {
      return;
    }
    if (text.startsWith('...', i)) {
      _token(PostgrestTokenKind.punctuation, i, i + 3);
      i += 3;
    }
    if (i < end && text[i] == '*') {
      _token(PostgrestTokenKind.punctuation, i, i + 1);
      return;
    }
    String? alias;
    var nameStart = i;
    var nameEnd = _opaque[i] ?? _nameEnd(i, end);
    if (!_templates.contains(i) &&
        nameEnd > i &&
        nameEnd < end &&
        text[nameEnd] == ':' &&
        !text.startsWith('::', nameEnd)) {
      alias = _unquote(text.substring(i, nameEnd));
      _token(PostgrestTokenKind.alias, i, nameEnd);
      _token(PostgrestTokenKind.punctuation, nameEnd, nameEnd + 1);
      nameStart = nameEnd + 1;
      if (nameStart < end &&
          _opaque.containsKey(nameStart) &&
          !_templates.contains(nameStart)) {
        return;
      }
      nameEnd = _opaque[nameStart] ?? _nameEnd(nameStart, end);
    }
    if (nameEnd == nameStart) {
      return;
    }
    final template = _templates.contains(nameStart);
    final name = template
        ? entityNameTemplate
        : _unquote(text.substring(nameStart, nameEnd));
    i = nameEnd;
    final hints = <String>[];
    while (i < end && text[i] == '!') {
      _token(PostgrestTokenKind.punctuation, i, i + 1);
      final hintEnd = _nameEnd(i + 1, end);
      _token(PostgrestTokenKind.hint, i + 1, hintEnd);
      hints.add(_unquote(text.substring(i + 1, hintEnd)));
      if (hintEnd == i + 1) {
        break;
      }
      i = hintEnd;
    }
    if (i < end && text[i] == '(') {
      final close = _closing(i, end);
      final inner = close < 0 ? end : close;
      if (!template &&
          hints.isEmpty &&
          _aggregates.contains(name) &&
          text.substring(i + 1, inner).trim().isEmpty) {
        _token(PostgrestTokenKind.function, nameStart, nameEnd);
        _token(PostgrestTokenKind.punctuation, i, i + 1);
        if (close >= 0) {
          _token(PostgrestTokenKind.punctuation, close, close + 1);
          _cast(close + 1, end);
        }
        return;
      }
      if (!template) {
        _token(PostgrestTokenKind.resource, nameStart, nameEnd);
      }
      _resources.add(
        PostgrestResource(
          name,
          nameStart,
          nameEnd,
          path: List.unmodifiable(path),
          alias: alias,
          hints: List.unmodifiable(hints),
        ),
      );
      _token(PostgrestTokenKind.punctuation, i, i + 1);
      _select(i + 1, inner, [...path, alias ?? name]);
      if (close >= 0) {
        _token(PostgrestTokenKind.punctuation, close, close + 1);
      }
      return;
    }
    if (template) {
      return;
    }
    _token(PostgrestTokenKind.column, nameStart, nameEnd);
    _columns.add(
      PostgrestColumn(
        name,
        nameStart,
        nameEnd,
        path: List.unmodifiable(path),
        use: PostgrestColumnUse.selected,
      ),
    );
    i = _jsonPath(i, end);
    if (i < end && text[i] == '.') {
      final functionEnd = _nameEnd(i + 1, end);
      if (functionEnd > i + 1 &&
          functionEnd < end &&
          text[functionEnd] == '(') {
        final close = _closing(functionEnd, end);
        _token(PostgrestTokenKind.punctuation, i, i + 1);
        _token(PostgrestTokenKind.function, i + 1, functionEnd);
        _token(PostgrestTokenKind.punctuation, functionEnd, functionEnd + 1);
        if (close < 0) {
          return;
        }
        _token(PostgrestTokenKind.punctuation, close, close + 1);
        i = close + 1;
      }
    }
    _cast(i, end);
  }

  // `order`: columns (`title`, `section(name)` of an embedded resource),
  // each with its direction and where the nulls go.
  void _order(int from, int to, List<String> path) {
    for (final (start, end) in _items(from, to)) {
      final i = _skipSpaces(start, end);
      if (i >= end || _opaque.containsKey(i)) {
        continue;
      }
      final nameEnd = _nameEnd(i, end);
      if (nameEnd == i) {
        continue;
      }
      final name = _unquote(text.substring(i, nameEnd));
      var j = nameEnd;
      if (j < end && text[j] == '(') {
        _token(PostgrestTokenKind.resource, i, nameEnd);
        _token(PostgrestTokenKind.punctuation, j, j + 1);
        final close = _closing(j, end);
        final inner = close < 0 ? end : close;
        final columnStart = _skipSpaces(j + 1, inner);
        final columnEnd = _nameEnd(columnStart, inner);
        if (columnEnd > columnStart) {
          _token(PostgrestTokenKind.column, columnStart, columnEnd);
          _columns.add(
            PostgrestColumn(
              _unquote(text.substring(columnStart, columnEnd)),
              columnStart,
              columnEnd,
              path: List.unmodifiable([...path, name]),
              use: PostgrestColumnUse.ordered,
            ),
          );
          _jsonPath(columnEnd, inner);
        }
        if (close < 0) {
          continue;
        }
        _token(PostgrestTokenKind.punctuation, close, close + 1);
        j = close + 1;
      } else {
        _token(PostgrestTokenKind.column, i, nameEnd);
        _columns.add(
          PostgrestColumn(
            name,
            i,
            nameEnd,
            path: List.unmodifiable(path),
            use: PostgrestColumnUse.ordered,
          ),
        );
        j = _jsonPath(nameEnd, end);
      }
      while (j < end && text[j] == '.') {
        final wordEnd = _nameEnd(j + 1, end);
        final word = text.substring(j + 1, wordEnd);
        _token(PostgrestTokenKind.punctuation, j, j + 1);
        if (_orderWords.contains(word)) {
          _token(PostgrestTokenKind.keyword, j + 1, wordEnd);
        } else {
          _token(PostgrestTokenKind.value, j + 1, wordEnd);
          _problem(
            'orders by $name "$word", which the REST API does not know: '
            'asc, desc, nullsfirst or nullslast',
            j + 1,
            wordEnd,
          );
        }
        if (wordEnd == j + 1) {
          break;
        }
        j = wordEnd;
      }
    }
  }

  // `limit` and `offset`: a number, or a place.
  void _window(int from, int to, String key) {
    if (from < to && _opaque[from] == to) {
      return;
    }
    final value = text.substring(from, to);
    if (RegExp(r'^\d+$').hasMatch(value)) {
      _token(PostgrestTokenKind.number, from, to);
      return;
    }
    _around(PostgrestTokenKind.value, from, to);
    _problem('gives $key "$value", not a number of rows', from, to);
  }

  // `or` and `and`: a group of conditions in brackets.
  void _logic(int from, int to, List<String> path) {
    final i = _skipSpaces(from, to);
    if (i >= to || text[i] != '(') {
      _around(PostgrestTokenKind.value, from, to);
      _problem(
        'gives a logical operator no group: write its conditions in '
        'brackets, or=(title.eq.:title,year.gt.:year)',
        from,
        to,
      );
      return;
    }
    _group(i, to, path);
  }

  // The group whose `(` is at [open]: its conditions, and groups in it.
  void _group(int open, int to, List<String> path) {
    final close = _closing(open, to);
    final inner = close < 0 ? to : close;
    _token(PostgrestTokenKind.punctuation, open, open + 1);
    for (final (start, end) in _items(open + 1, inner)) {
      _condition(_skipSpaces(start, end), end, path);
    }
    if (close >= 0) {
      _token(PostgrestTokenKind.punctuation, close, close + 1);
    }
  }

  // A condition of a group: `[not.]and(...)`, `[not.]or(...)`, or
  // `[resource.]column.[not.]operator.operand`.
  void _condition(int start, int end, List<String> path) {
    var i = start;
    if (i >= end || (_opaque.containsKey(i) && !_templates.contains(i))) {
      return;
    }
    if (text.startsWith('not.', i)) {
      _token(PostgrestTokenKind.operator, i, i + 3);
      _token(PostgrestTokenKind.punctuation, i + 3, i + 4);
      i += 4;
    }
    final wordEnd = _nameEnd(i, end);
    final word = text.substring(i, wordEnd);
    if ((word == 'and' || word == 'or') &&
        wordEnd < end &&
        text[wordEnd] == '(') {
      _token(PostgrestTokenKind.operator, i, wordEnd);
      _group(wordEnd, end, path);
      return;
    }
    final resources = <String>[];
    while (true) {
      final nameEnd = _opaque[i] ?? _nameEnd(i, end);
      if (nameEnd == i) {
        return;
      }
      final template = _templates.contains(i);
      final name = template
          ? entityNameTemplate
          : _unquote(text.substring(i, nameEnd));
      final pathEnd = _jsonPathEnd(nameEnd, end);
      if (pathEnd >= end || text[pathEnd] != '.') {
        return;
      }
      var w = pathEnd + 1;
      if (text.startsWith('not.', w)) {
        w += 4;
      }
      final operatorEnd = _letters(w, end);
      if (!template &&
          postgrestOperators.contains(text.substring(w, operatorEnd)) &&
          operatorEnd < end &&
          '.('.contains(text[operatorEnd])) {
        final columnPath = List<String>.unmodifiable([...path, ...resources]);
        _token(PostgrestTokenKind.column, i, nameEnd);
        _columns.add(
          PostgrestColumn(
            name,
            i,
            nameEnd,
            path: columnPath,
            use: PostgrestColumnUse.filtered,
          ),
        );
        _jsonPath(nameEnd, end);
        _token(PostgrestTokenKind.punctuation, pathEnd, pathEnd + 1);
        _filterValue(pathEnd + 1, end, name, columnPath);
        return;
      }
      if (!template) {
        _token(PostgrestTokenKind.resource, i, nameEnd);
      }
      resources.add(name);
      _token(PostgrestTokenKind.punctuation, pathEnd, pathEnd + 1);
      i = pathEnd + 1;
    }
  }

  // ------------------------------------------------------------- helpers

  // The items of [from]..[to], split at the commas outside brackets,
  // quotes, places and templates.
  List<(int, int)> _items(int from, int to) {
    final items = <(int, int)>[];
    var start = from;
    var depth = 0;
    for (var i = from; i < to; i++) {
      if (_opaque[i] case final end?) {
        i = end - 1;
        continue;
      }
      final c = text[i];
      if (c == '"') {
        i = _quoteEnd(i, to) - 1;
        continue;
      }
      switch (c) {
        case '(' || '{':
          depth++;
        case ')' || '}':
          if (depth > 0) {
            depth--;
          }
        case ',' when depth == 0:
          items.add((start, i));
          _token(PostgrestTokenKind.punctuation, i, i + 1);
          start = i + 1;
      }
    }
    return items..add((start, to));
  }

  // The bracket that closes the one at [open], before [end]; -1 when none
  // does.
  int _closing(int open, int end) {
    var depth = 0;
    for (var i = open; i < end; i++) {
      if (i > open) {
        if (_opaque[i] case final stop?) {
          i = stop - 1;
          continue;
        }
      }
      final c = text[i];
      if (c == '"' && i > open) {
        i = _quoteEnd(i, end) - 1;
        continue;
      }
      if (c == '(' || c == '{') {
        depth++;
      } else if (c == ')' || c == '}') {
        depth--;
        if (depth == 0) {
          return i;
        }
      }
    }
    return -1;
  }

  // The end (exclusive) of the quoted text at [start], before [end].
  int _quoteEnd(int start, int end) {
    var j = start + 1;
    while (j < end) {
      if (text[j] == r'\') {
        j += 2;
        continue;
      }
      if (text[j] == '"') {
        return j + 1;
      }
      j++;
    }
    return end;
  }

  int _skipSpaces(int i, int end) {
    var j = i;
    while (j < end && text[j] == ' ') {
      j++;
    }
    return j;
  }

  int _letters(int i, int end) {
    var j = i;
    while (j < end && _isLetter(text.codeUnitAt(j))) {
      j++;
    }
    return j;
  }

  // The end of the name at [i]: letters, digits, `_` and `$`, or a name in
  // quotes.
  int _nameEnd(int i, int end) {
    if (i < end && text[i] == '"') {
      return _quoteEnd(i, end);
    }
    var j = i;
    while (j < end && _isNameChar(text.codeUnitAt(j))) {
      j++;
    }
    return j;
  }

  static String _unquote(String name) =>
      name.length >= 2 && name.startsWith('"') && name.endsWith('"')
      ? name.substring(1, name.length - 1)
      : name;

  // The JSON path at [i] (`->color`, `->>name`): its end, with its tokens.
  int _jsonPath(int i, int end) {
    var j = i;
    while (j < end && text.startsWith('->', j)) {
      final arrow = text.startsWith('->>', j) ? 3 : 2;
      final keyEnd = _nameEnd(j + arrow, end);
      _token(PostgrestTokenKind.jsonPath, j, keyEnd);
      if (keyEnd == j + arrow) {
        return keyEnd;
      }
      j = keyEnd;
    }
    return j;
  }

  // The end of the JSON path at [i], without tokens.
  int _jsonPathEnd(int i, int end) {
    var j = i;
    while (j < end && text.startsWith('->', j)) {
      final arrow = text.startsWith('->>', j) ? 3 : 2;
      final keyEnd = _nameEnd(j + arrow, end);
      if (keyEnd == j + arrow) {
        return keyEnd;
      }
      j = keyEnd;
    }
    return j;
  }

  // The cast at [i] (`::int`): its end, with its tokens.
  int _cast(int i, int end) {
    if (!text.startsWith('::', i)) {
      return i;
    }
    _token(PostgrestTokenKind.punctuation, i, i + 2);
    final typeEnd = _nameEnd(i + 2, end);
    _token(PostgrestTokenKind.cast, i + 2, typeEnd);
    return typeEnd;
  }
}
