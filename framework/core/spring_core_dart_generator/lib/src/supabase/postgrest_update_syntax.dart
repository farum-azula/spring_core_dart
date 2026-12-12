// The text of a `@PostgrestUpdate`, read once with the place of each of
// its columns.
//
// The build checks it: the Supabase part reads its own mistakes and the
// method's parameters ([PostgrestUpdateSource.problemsFor]), the data part
// compiles its expressions after those of the `@PostgrestQuery` and checks
// its columns against the entity ([PostgrestStoreQuerySyntax]). The
// Supabase starter's `PostgrestUpdateText` reads the text again at run
// time with the same rules and the same sentences.

import 'dart:convert';

import 'package:spring_core_dart_generator/src/supabase/postgrest_query_syntax.dart';

/// A column a `@PostgrestUpdate` sets, and where its key is in the text.
final class PostgrestUpdateColumn {
  /// The column [name], whose key spans [start] to [end] (exclusive, the
  /// quotes included); [parameter] names the parameter of its value
  /// (`:name`).
  const PostgrestUpdateColumn(
    this.name,
    this.start,
    this.end, {
    this.parameter,
  });

  /// The column, without quotes.
  final String name;

  /// The parameter whose argument is the value (`"done": :done`); null
  /// for a JSON value or an expression.
  final String? parameter;

  /// Where its key starts in the text.
  final int start;

  /// Where its key ends in the text (exclusive).
  final int end;
}

/// The text of a `@PostgrestUpdate` read once: a JSON object of columns
/// and their values (JSON, `:name`, `:#{...}`), or one parameter
/// (`:patch`), whose object's properties are the change.
///
/// ```dart
/// final change = PostgrestUpdateSource.parse(
///   '{"pinned": false, "updated_at": :#{#now}}',
/// );
/// change.columns.map((c) => c.name); // (pinned, updated_at)
/// change.expressions; // [#now]
/// ```
final class PostgrestUpdateSource {
  PostgrestUpdateSource._(
    this.text,
    this.columns,
    this.problems,
    this.object,
    this._names,
    this.expressions,
  );

  /// Reads [text]; what is wrong with it is in [problems].
  factory PostgrestUpdateSource.parse(String text) {
    final reader = _UpdateReader(text)..read();
    return PostgrestUpdateSource._(
      text,
      List.unmodifiable(reader.columns),
      List.unmodifiable(reader.problems),
      reader.object,
      reader.names,
      List.unmodifiable(reader.expressions),
    );
  }

  /// The text.
  final String text;

  /// The columns the JSON object sets, in its order; empty for a whole
  /// object.
  final List<PostgrestUpdateColumn> columns;

  /// Its own mistakes: no JSON object, a key that is no string, a value
  /// that is no JSON, a column set twice, an expression not closed.
  final List<String> problems;

  /// The parameter whose object is the whole change (`:patch`); null for
  /// a JSON object of columns.
  final String? object;

  final Set<String> _names;

  /// The SpEL of the `:#{...}` places, in the order of the text: compiled
  /// by the build, evaluated by the starter after those of the
  /// `@PostgrestQuery`.
  final List<String> expressions;

  /// The names of the method's parameters the text uses by `:name`.
  Set<String> get names => {?object, ..._names};

  /// The ones of [parameters] (the method's, in order) the text uses: by
  /// `:name`, and in its expressions by `#name`, `#p0` or `#a0`; all of
  /// them when an expression reads the arguments as a whole.
  Set<String> usedOf(List<String> parameters) {
    final used = {...names};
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
  /// sentence each after [where] (`Notes.unpin: @PostgrestUpdate`): its
  /// own mistakes and a `:name` that names no parameter. A parameter it
  /// leaves out is the `@PostgrestQuery`'s to tell
  /// ([PostgrestQuerySource.problemsFor]).
  List<String> problemsFor(String where, List<String> parameters) {
    final known = parameters.isEmpty
        ? 'it has none'
        : 'its parameters: ${parameters.join(', ')}';
    return [
      for (final problem in problems) '$where $problem',
      for (final name in names)
        if (!parameters.contains(name))
          '$where names :$name, which is no parameter of the method ($known)',
    ];
  }
}

final _identifier = RegExp('[A-Za-z_][A-Za-z0-9_]*');

// Reads the text of a `@PostgrestUpdate`, with the starter's rules and
// sentences.
final class _UpdateReader {
  _UpdateReader(this.text);

  final String text;
  final columns = <PostgrestUpdateColumn>[];
  final problems = <String>[];
  final expressions = <String>[];
  final names = <String>{};
  String? object;
  var _at = 0;

  // The parameter of the value just read; null for another value.
  String? _parameter;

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
    final seen = <String>{};
    while (true) {
      _space();
      if (!_peek('"')) {
        problems.add(
          'has a key that is no JSON string at "${_excerpt(_at)}": write '
          '"column"',
        );
        return;
      }
      final keyStart = _at;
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
      _parameter = null;
      if (!_value(column ?? '')) {
        return;
      }
      if (column != null) {
        if (!seen.add(column)) {
          problems.add('sets the column $column twice');
        }
        columns.add(
          PostgrestUpdateColumn(
            column,
            keyStart,
            keyEnd,
            parameter: _parameter,
          ),
        );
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

  // Reads the value of [column] at the cursor and steps over it; false
  // after a problem.
  bool _value(String column) {
    if (text.startsWith(':#{', _at)) {
      final close = closingBrace(text, _at + 3);
      if (close < 0) {
        problems.add('has an expression that is not closed: ${_excerpt(_at)}');
        return false;
      }
      expressions.add(text.substring(_at + 3, close).trim());
      _at = close + 1;
      return true;
    }
    if (_peek(':')) {
      final name = _identifier.matchAsPrefix(text, _at + 1)?[0];
      if (name == null) {
        problems.add(
          'has the value of $column at "${_excerpt(_at)}", which is no JSON, '
          'no :name and no :#{...}',
        );
        return false;
      }
      names.add(name);
      _parameter = name;
      _at += 1 + name.length;
      return true;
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
      return false;
    }
    _at = end;
    return true;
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
