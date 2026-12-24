// A space or a comment, a quoted text or name, a semicolon, a word, or any
// other character. What is quoted or commented ends with the script when
// nothing closes it: SQLite then says so.
final _token = RegExp(
  r'(\s+|--[^\n]*|/\*[^]*?(?:\*/|$))'
  "|'[^']*'?"
  r'|"[^"]*"?|`[^`]*`?|\[[^\]]*\]?|;|[\w$\u0080-\uffff]+|[^]',
);

// Where in a statement the reading is, as far as a trigger is concerned:
// the semicolons of its body end none.
enum _Place {
  start,
  explain,
  create,
  trigger,
  triggerSemicolon,
  triggerEnd,
  other,
}

/// The statements of [script], each with its semicolon and the comments
/// before it, cut where SQLite's own shell cuts them (`sqlite3_complete`): a
/// `CREATE TRIGGER` ends with the semicolon after `; END`.
List<String> sqliteStatements(String script) {
  final statements = <String>[];
  var place = _Place.start;
  var from = 0;
  for (final token in _token.allMatches(script)) {
    if (token[1] != null) {
      continue;
    }
    final next = _next(place, token[0]!.toUpperCase());
    if (next == _Place.start) {
      if (place != _Place.start) {
        statements.add(script.substring(from, token.end));
      }
      from = token.end;
    }
    place = next;
  }
  if (place != _Place.start) {
    statements.add(script.substring(from));
  }
  return statements;
}

_Place _next(_Place place, String word) => switch ((place, word)) {
  (.trigger || .triggerSemicolon, ';') => .triggerSemicolon,
  (.triggerSemicolon, 'END') => .triggerEnd,
  (_, ';') => .start,
  (.trigger || .triggerSemicolon || .triggerEnd, _) => .trigger,
  (.start, 'EXPLAIN') => .explain,
  (.start || .explain, 'CREATE') => .create,
  (.explain, _) => .explain,
  (.create, 'TEMP' || 'TEMPORARY') => .create,
  (.create, 'TRIGGER') => .trigger,
  _ => .other,
};
