import 'dart:typed_data';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_criteria.dart';

/// The text of a `@PostgrestQuery`, read once: its parameters, each a key
/// and a value, and in the values the places of the method's parameters
/// (`:name`).
///
/// ```dart
/// final text = PostgrestQueryText.parse('tag=eq.:tag&or=(a.eq.:a,b.in.:b)');
/// text.bind({'tag': 'x', 'a': 'y,z', 'b': [1, 2]}, const PostgrestCriteria());
/// // tag=eq.x, or=(a.eq."y,z",b.in.(1,2))
/// ```
final class PostgrestQueryText {
  PostgrestQueryText._(this._parameters, this._problems);

  /// Reads [text]; what is wrong with it is told by [problemsFor].
  factory PostgrestQueryText.parse(String text) {
    final problems = <String>[];
    final parameters = <_Parameter>[];
    final source = text.startsWith('?') ? text.substring(1) : text;
    if (source.trim().isEmpty) {
      problems.add(
        'has no text: write the query parameters of the REST API, '
        'select=*&title=eq.:title',
      );
      return PostgrestQueryText._(parameters, problems);
    }
    final given = <String>{};
    for (final pair in _split(source)) {
      final equals = pair.indexOf('=');
      if (equals < 0) {
        problems.add(
          pair.isEmpty
              ? 'has an empty parameter: two & in a row, or one at an end'
              : 'has the parameter "$pair" without a value: $pair=...',
        );
        continue;
      }
      if (equals == 0) {
        problems.add('has a value without a name: "$pair"');
        continue;
      }
      final key = pair.substring(0, equals);
      if (_once.contains(key) && !given.add(key)) {
        problems.add('gives $key twice');
      }
      final value = _Value.parse(key, pair.substring(equals + 1), problems);
      if (_namesColumns.contains(key.split('.').last)) {
        for (final placeholder in value.placeholders) {
          problems.add(
            'puts :${placeholder.name} in $key, which names columns: a '
            'parameter is a value (of a filter, limit, offset)',
          );
        }
      }
      parameters.add(_Parameter(key, value));
    }
    return PostgrestQueryText._(parameters, problems);
  }

  final List<_Parameter> _parameters;
  final List<String> _problems;

  /// The names of the method's parameters the text uses, in order.
  Set<String> get names => {
    for (final parameter in _parameters)
      for (final placeholder in parameter.value.placeholders) placeholder.name,
  };

  /// What is wrong with the text for a method with [parameters], a
  /// sentence each after [where] (`NoteRepository.byTag: @PostgrestQuery`):
  /// its own mistakes, a `:name` that names no parameter, a parameter it
  /// leaves out.
  List<String> problemsFor(String where, List<String> parameters) {
    final used = names;
    final known = parameters.isEmpty
        ? 'it has none'
        : 'its parameters: ${parameters.join(', ')}';
    return [
      for (final problem in _problems) '$where $problem',
      for (final name in used)
        if (!parameters.contains(name))
          '$where names :$name, which is no parameter of the method ($known)',
      for (final parameter in parameters)
        if (!used.contains(parameter)) _leftOut(where, parameter),
    ];
  }

  static String _leftOut(String where, String parameter) =>
      "$where leaves out the parameter '$parameter': write :$parameter "
      'where its value goes, or remove the parameter';

  /// The query parameters with the [arguments] (by the names of the
  /// method's parameters) in place of their `:name`, written by [values]:
  /// a value after an operator as it is, one in a group or a list quoted,
  /// a collection as a list.
  ///
  /// Throws an [InvalidDataAccessApiUsageException] for a null anywhere
  /// but after `is.` ([where] names the method).
  List<MapEntry<String, String>> bind(
    Map<String, Object?> arguments,
    PostgrestCriteria values, {
    required String where,
  }) => [
    for (final parameter in _parameters)
      MapEntry(
        parameter.key,
        parameter.value.bound(arguments, values, where: where),
      ),
  ];

  // The parameters given once: twice would leave the API to pick one.
  static const _once = {'select', 'order', 'limit', 'offset'};

  // The parameters whose values name columns, not data (also those of an
  // embedded resource: `lines.order`).
  static const _namesColumns = {'select', 'order'};

  // The parameters of [text], split at every `&` but one in quoted text
  // inside brackets (`in.("a&b")`).
  static List<String> _split(String text) {
    final pairs = <String>[];
    var start = 0;
    var depth = 0;
    var quoted = false;
    for (var index = 0; index < text.length; index++) {
      final char = text[index];
      if (quoted) {
        if (char == r'\') {
          index++;
        } else if (char == '"') {
          quoted = false;
        }
        continue;
      }
      switch (char) {
        case '"' when depth > 0:
          quoted = true;
        case '(' || '{':
          depth++;
        case ')' || '}' when depth > 0:
          depth--;
        case '&':
          pairs.add(text.substring(start, index));
          start = index + 1;
      }
    }
    return pairs..add(text.substring(start));
  }
}

final class _Parameter {
  _Parameter(this.key, this.value);

  final String key;
  final _Value value;
}

// The value of a parameter: text, and the places of the method's
// parameters in it.
final class _Value {
  _Value(this._segments);

  // Read from [text], the value of [key]; its mistakes are added to
  // [problems].
  factory _Value.parse(String key, String text, List<String> problems) {
    final segments = <Object>[];
    final literal = StringBuffer();
    final open = <String>[];
    var quoted = false;
    for (var index = 0; index < text.length; index++) {
      final char = text[index];
      if (quoted) {
        literal.write(char);
        if (char == r'\' && index + 1 < text.length) {
          literal.write(text[++index]);
        } else if (char == '"') {
          quoted = false;
        }
        continue;
      }
      if (char == ':') {
        if (_Placeholder.at(text, index, inBrackets: open.isNotEmpty)
            case final placeholder?) {
          if (literal.isNotEmpty) {
            segments.add(literal.toString());
            literal.clear();
          }
          segments.add(placeholder);
          index += placeholder.name.length;
          continue;
        }
      }
      literal.write(char);
      switch (char) {
        case '"' when open.isNotEmpty:
          quoted = true;
        case '(' || '{':
          open.add(char);
        case ')' || '}':
          final opening = char == ')' ? '(' : '{';
          if (open.isEmpty || open.last != opening) {
            problems.add(
              'closes a "$opening" that is not open: $key=$text',
            );
          } else {
            open.removeLast();
          }
      }
    }
    if (quoted) {
      problems.add('leaves a quote open: $key=$text');
    }
    for (final bracket in open) {
      problems.add('leaves a "$bracket" open: $key=$text');
    }
    if (literal.isNotEmpty) {
      segments.add(literal.toString());
    }
    return _Value(segments);
  }

  // Text (`String`) and places (`_Placeholder`), in order.
  final List<Object> _segments;

  Iterable<_Placeholder> get placeholders =>
      _segments.whereType<_Placeholder>();

  String bound(
    Map<String, Object?> arguments,
    PostgrestCriteria values, {
    required String where,
  }) {
    final out = StringBuffer();
    for (final segment in _segments) {
      out.write(switch (segment) {
        final _Placeholder placeholder => placeholder.bound(
          arguments[placeholder.name],
          values,
          where: where,
        ),
        _ => segment,
      });
    }
    return out.toString();
  }
}

// The place of a method's parameter in a value: `:name` where a value
// goes.
final class _Placeholder {
  _Placeholder(
    this.name, {
    required this.inBrackets,
    required this.enclosed,
    required this.afterIs,
  });

  // The place at [index] of [text] (a `:`), or null when the `:` is text:
  // a place follows the start of the value, a `.`, a `(`, a `{` or a `,`
  // (`eq.:title`, `in.(:ids)`), not a letter (`section:sections`, an
  // alias) or a digit (`10:30`).
  static _Placeholder? at(
    String text,
    int index, {
    required bool inBrackets,
  }) {
    final before = index == 0 ? null : text[index - 1];
    if (before != null && !'.({,'.contains(before)) {
      return null;
    }
    final name = _name.matchAsPrefix(text, index + 1)?[0];
    if (name == null) {
      return null;
    }
    final end = index + 1 + name.length;
    final after = end < text.length ? text[end] : null;
    final head = text.substring(0, index);
    return _Placeholder(
      name,
      inBrackets: inBrackets,
      enclosed:
          (before == '(' && after == ')') || (before == '{' && after == '}'),
      afterIs:
          head.endsWith('is.') &&
          (head.length == 3 || '.(,'.contains(head[head.length - 4])),
    );
  }

  static final _name = RegExp('[A-Za-z_][A-Za-z0-9_]*');

  final String name;

  // Inside a group or a list, where text is quoted.
  final bool inBrackets;

  // Alone between the brackets of a list (`in.(:ids)`, `cs.{:tags}`): a
  // collection gives its items.
  final bool enclosed;

  // After `is.`, the one operator a null goes with.
  final bool afterIs;

  String bound(
    Object? value,
    PostgrestCriteria values, {
    required String where,
  }) {
    if (value == null) {
      if (!afterIs) {
        throw InvalidDataAccessApiUsageException(
          '$where: the argument of :$name is null, and the text compares '
          'with it: eq.null compares with the text "null". Write the '
          'condition is.:$name for a null, or pass a value',
        );
      }
      return 'null';
    }
    if (value is Iterable<Object?> && value is! TypedData) {
      final items = value.map(values.quoted).join(',');
      return enclosed ? items : '($items)';
    }
    return inBrackets ? values.quoted(value) : values.scalar(value);
  }
}
