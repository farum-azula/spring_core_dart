/// A destination pattern, compiled once: `notes/{id}`, `delete:{id:\d+}`,
/// `files/*`.
///
/// - `{name}` takes one segment (up to the next [separator]);
/// - `{name:regex}` takes what matches the expression, within a segment;
/// - `*` at the end takes the rest, separators included;
/// - anything else matches itself.
///
/// Spring (Java): `AntPathMatcher` and `PathPatternRouteMatcher` with a
/// separator of their own.
final class DestinationPattern {
  DestinationPattern._(
    this.pattern,
    this.separator,
    this._regExp,
    this.variableNames,
    this.literalLength,
  );

  /// Compiles [pattern], segments split by [separator]; a malformed one
  /// (an unclosed `{`, a `*` before the end, a variable twice) throws a
  /// [FormatException].
  factory DestinationPattern.parse(String pattern, {String separator = '/'}) {
    final buffer = StringBuffer('^');
    final names = <String>[];
    var literal = 0;
    var i = 0;
    while (i < pattern.length) {
      final char = pattern[i];
      if (char == '{') {
        final end = _closing(pattern, i);
        final body = pattern.substring(i + 1, end);
        final colon = body.indexOf(':');
        final name = colon < 0 ? body : body.substring(0, colon);
        if (!RegExp(r'^[A-Za-z_]\w*$').hasMatch(name)) {
          throw FormatException('Not a variable name: "$name"', pattern, i);
        }
        if (names.contains(name)) {
          throw FormatException('The variable {$name} twice', pattern, i);
        }
        names.add(name);
        final expression = colon < 0
            ? '[^${RegExp.escape(separator)}]+'
            : body.substring(colon + 1);
        buffer.write('(?<$name>$expression)');
        i = end + 1;
      } else if (char == '*') {
        if (i != pattern.length - 1) {
          throw FormatException('* is only allowed at the end', pattern, i);
        }
        buffer.write('(?<_rest>.*)');
        i++;
      } else {
        buffer.write(RegExp.escape(char));
        literal++;
        i++;
      }
    }
    buffer.write(r'$');
    return DestinationPattern._(
      pattern,
      separator,
      RegExp(buffer.toString()),
      List.unmodifiable(names),
      literal,
    );
  }

  /// The pattern as written.
  final String pattern;

  /// What separates segments.
  final String separator;

  final RegExp _regExp;

  /// The variables, in order.
  final List<String> variableNames;

  /// How many characters match only themselves: the more, the more
  /// specific the pattern.
  final int literalLength;

  /// Whether the pattern has no variable and no `*`: it matches one
  /// destination.
  bool get isExact => variableNames.isEmpty && !pattern.endsWith('*');

  /// The variables of [destination] when it matches, else `null`.
  Map<String, String>? match(String destination) {
    final match = _regExp.firstMatch(destination);
    if (match == null) {
      return null;
    }
    return {for (final name in variableNames) name: match.namedGroup(name)!};
  }

  static int _closing(String pattern, int start) {
    var depth = 0;
    for (var i = start; i < pattern.length; i++) {
      if (pattern[i] == '{') depth++;
      if (pattern[i] == '}' && --depth == 0) return i;
    }
    throw FormatException('An unclosed {', pattern, start);
  }

  @override
  String toString() => pattern;
}
