/// The rows of a CSV text (RFC 4180: quoted fields may hold commas,
/// quotes doubled and new lines).
List<List<String>> csvRows(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"' && i + 1 < text.length && text[i + 1] == '"') {
        field.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add('$field');
      field.clear();
    } else if (c == '\n') {
      row.add('$field');
      field.clear();
      rows.add(row);
      row = <String>[];
    } else if (c != '\r') {
      field.write(c);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty) {
    rows.add([...row, '$field']);
  }
  return rows;
}

/// The token ids of a list written as `[1, 2, 3]`.
List<int> csvTokens(String list) => [
  for (final token in list.replaceAll(RegExp(r'[\[\]\s]'), '').split(','))
    if (token.isNotEmpty) int.parse(token),
];
