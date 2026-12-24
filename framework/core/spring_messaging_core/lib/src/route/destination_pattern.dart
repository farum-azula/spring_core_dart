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
/// ```dart
/// final pattern = DestinationPattern.parse('notes/{id}/tags/{tag}');
/// pattern.match('notes/12/tags/home'); // {id: 12, tag: home}
/// pattern.match('notes/12'); // null
/// ```
///
/// Spring (Java): `PathPattern` (`PathPatternParser`), and
/// `PathPatternRouteMatcher` with a separator of its own. Spring's `*`
/// stays within a segment and `**` takes the rest; here a destination
/// has one wildcard, the `*` at the end.
final class DestinationPattern._(
  /// The pattern as written.
  final String pattern,

  /// What separates segments.
  final String separator,
  final List<_Segment> _segments,

  /// The variables, in order.
  final List<String> variableNames,

  /// How many characters match only themselves (separators included).
  final int literalLength,

  /// The pattern without the names of its variables: `notes/{}` of
  /// `notes/{id}`, `notes/{:\d+}` of `notes/{id:\d+}`. Two patterns of one
  /// shape match the same destinations.
  final String shape,

  /// How specific the pattern is among those that may match the same
  /// destination: the higher, the earlier its route is asked.
  ///
  /// The more characters match only themselves ([literalLength]), the
  /// more specific the pattern. With as many, a pattern of one destination
  /// comes first, then one with a variable that has an expression of its
  /// own (`{id:\d+}`), then one whose variables take whatever a segment
  /// holds, and one that ends with `*` last.
  ///
  /// Spring (Java): the comparator of its path matcher
  /// (`AntPathMatcher.getPatternComparator`,
  /// `PathPattern.SPECIFICITY_COMPARATOR`), which counts the wildcards and
  /// the variables before the length. Here the text counts first: the
  /// pattern that spells out more of a destination is the one written for
  /// it.
  final int specificity,
) {
  /// Compiles [pattern], segments split by [separator]; a malformed one
  /// (an unclosed `{`, a `*` before the end, a variable twice) throws a
  /// [FormatException].
  factory parse(String pattern, {String separator = '/'}) =>
      _PatternParser(pattern, separator).parse();

  static const Map<String, String> _noVariables = {};

  /// Whether the pattern has no variable and no `*`: it matches one
  /// destination, itself.
  final bool isExact = variableNames.isEmpty && !pattern.endsWith('*');

  // What every matching destination starts with, asked before the
  // segments are.
  final String _literalPrefix = _literalPrefixOf(pattern);

  static String _literalPrefixOf(String pattern) {
    final variableAt = pattern.indexOf('{');
    if (variableAt >= 0) {
      return pattern.substring(0, variableAt);
    }
    return pattern.endsWith('*')
        ? pattern.substring(0, pattern.length - 1)
        : pattern;
  }

  /// The variables of [destination] when it matches, else `null`.
  Map<String, String>? match(String destination) {
    if (isExact) {
      return destination == pattern ? _noVariables : null;
    }
    if (!destination.startsWith(_literalPrefix)) {
      return null;
    }
    final variables = variableNames.isEmpty ? _noVariables : <String, String>{};
    final lastIndex = _segments.length - 1;
    var start = 0;
    for (var index = 0; index <= lastIndex; index++) {
      final segment = _segments[index];
      final separatorAt = destination.indexOf(separator, start);
      final end = separatorAt < 0 ? destination.length : separatorAt;
      if (segment is _RestSegment) {
        return segment.matches(
              destination,
              start,
              end,
              variables,
            )
            ? variables
            : null;
      }
      if ((index == lastIndex) != (separatorAt < 0) ||
          !segment.matches(
            destination,
            start,
            end,
            variables,
          )) {
        return null;
      }
      start = end + separator.length;
    }
    return variables;
  }

  @override
  String toString() => pattern;
}

/// What a pattern takes besides its own text, the least specific first:
/// of two patterns with as much text, the one of the later kind is asked
/// first.
enum _PatternKind() {
  /// Ends with `*`: the rest of the destination, whatever it holds.
  rest,

  /// Variables that take whatever their segments hold.
  variables,

  /// A variable with an expression of its own, which takes only what the
  /// expression matches.
  expressions,

  /// No variable and no `*`: one destination.
  exact,
}

/// One segment of a pattern, matched against the part of a destination
/// from `start` to `end` (the next separator, or the end): Spring's path
/// elements.
sealed class const _Segment() {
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
final class const _LiteralSegment(final String _text) extends _Segment {
  @override
  bool matches(
    String destination,
    int start,
    int end,
    Map<String, String> variables,
  ) => end - start == _text.length && destination.startsWith(_text, start);
}

/// `{name}`, the whole segment (Spring: `CaptureVariablePathElement`).
final class const _VariableSegment(final String _name) extends _Segment {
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
    variables[_name] = destination.substring(start, end);
    return true;
  }
}

/// Text and variables together, or a variable with an expression of its
/// own (Spring: `RegexPathElement`).
final class _RegexSegment(
  String source,
  final List<String> _variableNames,
) extends _Segment {
  final RegExp _expression = RegExp('^$source\$');

  @override
  bool matches(
    String destination,
    int start,
    int end,
    Map<String, String> variables,
  ) => _readVariables(
    _expression.firstMatch(destination.substring(start, end)),
    _variableNames,
    variables,
  );
}

/// The last segment, ending with `*`: what it starts with, then the rest
/// of the destination, separators included (Spring:
/// `WildcardTheRestPathElement`).
final class _RestSegment(
  String source,
  final List<String> _variableNames,
) extends _Segment {
  final RegExp? _start = source.isEmpty ? null : RegExp('^$source');

  @override
  bool matches(
    String destination,
    int start,
    int end,
    Map<String, String> variables,
  ) => switch (_start) {
    null => true,
    final expression => _readVariables(
      expression.matchAsPrefix(destination.substring(start, end)),
      _variableNames,
      variables,
    ),
  };
}

bool _readVariables(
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
/// `InternalPathPatternParser` does: a separator ends a segment, `{`
/// starts a variable (to its matching `}`), `*` takes the rest, anything
/// else is literal text.
final class _PatternParser(final String _pattern, final String _separator) {
  this {
    if (_separator.isEmpty) {
      throw ArgumentError.value(
        _separator,
        'separator',
        'is empty',
      );
    }
  }

  static final RegExp _variableName = RegExp(r'^[A-Za-z_]\w*$');

  // What a variable without an expression of its own takes: every
  // character up to the separator, whole. A character class cannot leave
  // out a separator of several characters (`[^::]` leaves out any colon).
  late final String _upToTheSeparator = _separator.length == 1
      ? '[^${RegExp.escape(_separator)}]+'
      : '(?:(?!${RegExp.escape(_separator)}).)+';

  final List<_Segment> _segments = [];
  final List<String> _variableNames = [];
  final StringBuffer _shape = StringBuffer();
  bool _hasOwnExpression = false;
  int _literalLength = 0;
  int _position = 0;

  // The segment being read: its expression, its text, its variables,
  // whether one of them has an expression of its own, and whether it ends
  // with `*`.
  final StringBuffer _segmentSource = StringBuffer();
  final StringBuffer _segmentText = StringBuffer();
  final List<String> _segmentVariables = [];
  bool _segmentHasOwnExpression = false;
  bool _segmentTakesTheRest = false;

  DestinationPattern parse() {
    while (_position < _pattern.length) {
      if (_pattern.startsWith(_separator, _position)) {
        _readSeparator();
      } else if (_pattern[_position] == '{') {
        _readVariable();
      } else if (_pattern[_position] == '*') {
        _readRest();
      } else {
        _readLiteral();
      }
    }
    _endSegment();
    return DestinationPattern._(
      _pattern,
      _separator,
      List.unmodifiable(_segments),
      List.unmodifiable(_variableNames),
      _literalLength,
      _shape.toString(),
      _literalLength * _PatternKind.values.length + _kind.index,
    );
  }

  _PatternKind get _kind {
    if (_segmentTakesTheRest) {
      return _PatternKind.rest;
    }
    if (_variableNames.isEmpty) {
      return _PatternKind.exact;
    }
    return _hasOwnExpression
        ? _PatternKind.expressions
        : _PatternKind.variables;
  }

  void _readSeparator() {
    _endSegment();
    _shape.write(_separator);
    _literalLength += _separator.length;
    _position += _separator.length;
  }

  // `{name}` or `{name:regex}`; a regex may hold braces of its own.
  void _readVariable() {
    final start = _position;
    final end = _closingBraceAfter(start);
    final body = _pattern.substring(start + 1, end);
    final colonAt = body.indexOf(':');
    final name = colonAt < 0 ? body : body.substring(0, colonAt);
    if (!_variableName.hasMatch(name)) {
      throw FormatException(
        'Not a variable name: "$name"',
        _pattern,
        start,
      );
    }
    if (_variableNames.contains(name)) {
      throw FormatException(
        'The variable {$name} twice',
        _pattern,
        start,
      );
    }
    _variableNames.add(name);
    _segmentVariables.add(name);
    _segmentHasOwnExpression = _segmentHasOwnExpression || colonAt >= 0;
    _hasOwnExpression = _hasOwnExpression || colonAt >= 0;
    final expression = colonAt < 0
        ? _upToTheSeparator
        : body.substring(colonAt + 1);
    _segmentSource.write('(?<$name>$expression)');
    _shape.write(colonAt < 0 ? '{}' : '{${body.substring(colonAt)}}');
    _position = end + 1;
  }

  void _readRest() {
    if (_position != _pattern.length - 1) {
      throw FormatException(
        '* is only allowed at the end',
        _pattern,
        _position,
      );
    }
    _segmentTakesTheRest = true;
    _shape.write('*');
    _position++;
  }

  void _readLiteral() {
    final character = _pattern[_position];
    _segmentSource.write(RegExp.escape(character));
    _segmentText.write(character);
    _shape.write(character);
    _literalLength++;
    _position++;
  }

  void _endSegment() {
    final variables = List<String>.unmodifiable(_segmentVariables);
    _segments.add(switch (variables) {
      _ when _segmentTakesTheRest => _RestSegment(
        _segmentSource.toString(),
        variables,
      ),
      [] => _LiteralSegment(_segmentText.toString()),
      [final name] when _segmentText.isEmpty && !_segmentHasOwnExpression =>
        _VariableSegment(name),
      _ => _RegexSegment(_segmentSource.toString(), variables),
    });
    _segmentSource.clear();
    _segmentText.clear();
    _segmentVariables.clear();
    _segmentHasOwnExpression = false;
  }

  int _closingBraceAfter(int start) {
    var depth = 0;
    for (var index = start; index < _pattern.length; index++) {
      if (_pattern[index] == '{') {
        depth++;
      } else if (_pattern[index] == '}' && --depth == 0) {
        return index;
      }
    }
    throw FormatException(
      'An unclosed {',
      _pattern,
      start,
    );
  }
}
