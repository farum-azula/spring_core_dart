/// A destination pattern, compiled once: `notes/{id}`, `delete:{id:\d+}`,
/// `files/*`.
///
/// - `{name}` takes one segment (up to the next [separator]);
/// - `{name:regex}` takes what matches the expression, within a segment;
/// - `*` at the end takes the rest, separators included;
/// - anything else matches itself.
///
/// A destination is matched a segment at a time, so no variable reaches
/// past its segment, whatever its expression.
///
/// Spring (Java): `PathPattern` (`PathPatternParser`), and
/// `PathPatternRouteMatcher` with a separator of its own.
final class DestinationPattern {
  DestinationPattern._(
    this.pattern,
    this.separator,
    this._segments,
    this.variableNames,
    this.literalLength,
  );

  /// Compiles [pattern], segments split by [separator]; a malformed one
  /// (an unclosed `{`, a `*` before the end, a variable twice) throws a
  /// [FormatException].
  factory DestinationPattern.parse(String pattern, {String separator = '/'}) =>
      _PatternParser(pattern, separator).parse();

  /// The pattern as written.
  final String pattern;

  /// What separates segments.
  final String separator;

  final List<_Segment> _segments;

  /// The variables, in order.
  final List<String> variableNames;

  /// How many characters match only themselves (separators included): the
  /// more, the more specific the pattern.
  final int literalLength;

  /// Whether the pattern has no variable and no `*`: it matches one
  /// destination.
  bool get isExact => variableNames.isEmpty && !pattern.endsWith('*');

  /// The variables of [destination] when it matches, else `null`.
  Map<String, String>? match(String destination) {
    final variables = <String, String>{};
    var start = 0;
    for (final (index, segment) in _segments.indexed) {
      final separatorAt = destination.indexOf(separator, start);
      final end = separatorAt < 0 ? destination.length : separatorAt;
      if (segment is _Rest) {
        return segment.matches(destination, start, end, variables)
            ? variables
            : null;
      }
      final last = index == _segments.length - 1;
      if (last != (separatorAt < 0) ||
          !segment.matches(destination, start, end, variables)) {
        return null;
      }
      start = end + separator.length;
    }
    return variables;
  }

  @override
  String toString() => pattern;
}

/// One segment of a pattern, matched against the part of a destination
/// from `start` to `end` (the next separator, or the end): Spring's path
/// elements.
sealed class _Segment {
  const _Segment();

  /// Whether that part of [destination] is this segment, its variables
  /// added to [variables].
  bool matches(
    String destination,
    int start,
    int end,
    Map<String, String> variables,
  );
}

/// Text that matches itself (Spring: `LiteralPathElement`).
final class _Text extends _Segment {
  const _Text(this.text);

  final String text;

  @override
  bool matches(
    String destination,
    int start,
    int end,
    Map<String, String> variables,
  ) => end - start == text.length && destination.startsWith(text, start);
}

/// `{name}`, the whole segment (Spring: `CaptureVariablePathElement`).
final class _Variable extends _Segment {
  const _Variable(this.name);

  final String name;

  @override
  bool matches(
    String destination,
    int start,
    int end,
    Map<String, String> variables,
  ) {
    if (end == start) {
      return false;
    }
    variables[name] = destination.substring(start, end);
    return true;
  }
}

/// Text and variables together, or a variable's own expression (Spring:
/// `RegexPathElement`).
final class _Expression extends _Segment {
  _Expression(String source, this.variableNames)
    : _expression = RegExp('^$source\$');

  final RegExp _expression;
  final List<String> variableNames;

  @override
  bool matches(
    String destination,
    int start,
    int end,
    Map<String, String> variables,
  ) => _read(
    _expression.firstMatch(destination.substring(start, end)),
    variableNames,
    variables,
  );
}

/// The last segment, ending with `*`: what it starts with, then the rest
/// of the destination, separators included (Spring:
/// `WildcardTheRestPathElement`).
final class _Rest extends _Segment {
  _Rest(String source, this.variableNames)
    : _start = source.isEmpty ? null : RegExp('^$source');

  final RegExp? _start;
  final List<String> variableNames;

  @override
  bool matches(
    String destination,
    int start,
    int end,
    Map<String, String> variables,
  ) => switch (_start) {
    null => true,
    final expression => _read(
      expression.matchAsPrefix(destination.substring(start, end)),
      variableNames,
      variables,
    ),
  };
}

bool _read(
  Match? match,
  List<String> names,
  Map<String, String> variables,
) {
  if (match is! RegExpMatch) {
    return false;
  }
  for (final name in names) {
    variables[name] = match.namedGroup(name)!;
  }
  return true;
}

/// Reads a pattern a character at a time into its segments, as Spring's
/// `InternalPathPatternParser` does: a separator ends a segment, `{` starts
/// a variable (to its matching `}`), `*` takes the rest, anything else is
/// literal text.
final class _PatternParser {
  _PatternParser(this.pattern, this.separator) {
    if (separator.isEmpty) {
      throw ArgumentError.value(separator, 'separator', 'is empty');
    }
  }

  static final _variableName = RegExp(r'^[A-Za-z_]\w*$');

  final String pattern;
  final String separator;

  final _segments = <_Segment>[];
  final _variableNames = <String>[];
  var _literalLength = 0;
  var _position = 0;

  // The segment being read: its expression, its text, its variables,
  // whether one of them has an expression of its own, and whether it ends
  // with `*`.
  final _source = StringBuffer();
  final _text = StringBuffer();
  final _segmentVariables = <String>[];
  var _ownExpression = false;
  var _takesTheRest = false;

  DestinationPattern parse() {
    while (_position < pattern.length) {
      if (pattern.startsWith(separator, _position)) {
        _separator();
      } else if (pattern[_position] == '{') {
        _variable();
      } else if (pattern[_position] == '*') {
        _rest();
      } else {
        _literal();
      }
    }
    _endSegment();
    return DestinationPattern._(
      pattern,
      separator,
      List.unmodifiable(_segments),
      List.unmodifiable(_variableNames),
      _literalLength,
    );
  }

  void _separator() {
    _endSegment();
    _literalLength += separator.length;
    _position += separator.length;
  }

  // `{name}` or `{name:regex}`; a regex may hold braces of its own.
  void _variable() {
    final start = _position;
    final end = _closingBrace(start);
    final body = pattern.substring(start + 1, end);
    final colon = body.indexOf(':');
    final name = colon < 0 ? body : body.substring(0, colon);
    if (!_variableName.hasMatch(name)) {
      throw FormatException('Not a variable name: "$name"', pattern, start);
    }
    if (_variableNames.contains(name)) {
      throw FormatException('The variable {$name} twice', pattern, start);
    }
    _variableNames.add(name);
    _segmentVariables.add(name);
    _ownExpression = _ownExpression || colon >= 0;
    final expression = colon < 0
        ? '[^${RegExp.escape(separator)}]+'
        : body.substring(colon + 1);
    _source.write('(?<$name>$expression)');
    _position = end + 1;
  }

  void _rest() {
    if (_position != pattern.length - 1) {
      throw FormatException('* is only allowed at the end', pattern, _position);
    }
    _takesTheRest = true;
    _position++;
  }

  void _literal() {
    final char = pattern[_position];
    _source.write(RegExp.escape(char));
    _text.write(char);
    _literalLength++;
    _position++;
  }

  void _endSegment() {
    final variables = List<String>.unmodifiable(_segmentVariables);
    _segments.add(switch (variables) {
      _ when _takesTheRest => _Rest(_source.toString(), variables),
      [] => _Text(_text.toString()),
      [final name] when _text.isEmpty && !_ownExpression => _Variable(name),
      _ => _Expression(_source.toString(), variables),
    });
    _source.clear();
    _text.clear();
    _segmentVariables.clear();
    _ownExpression = false;
  }

  int _closingBrace(int start) {
    var depth = 0;
    for (var i = start; i < pattern.length; i++) {
      if (pattern[i] == '{') {
        depth++;
      } else if (pattern[i] == '}' && --depth == 0) {
        return i;
      }
    }
    throw FormatException('An unclosed {', pattern, start);
  }
}
