// The build's check of the text of a `@PostgrestQuery`: the rules of the
// starter's `PostgrestQueryText` (which the generator does not import),
// the same sentences, so a mistake fails the build rather than the start
// of the application.

/// What is wrong with the `@PostgrestQuery` [text] of a method with
/// [parameters], a sentence each after [where]
/// (`NoteRepository.byTag: @PostgrestQuery`): its own mistakes (a bracket
/// or a quote left open, a parameter without a value, a `:name` in
/// `select` or `order`), a `:name` that names no parameter, a parameter it
/// leaves out. Empty when all is well.
///
/// ```dart
/// postgrestQueryProblems(
///   'Notes.byTag: @PostgrestQuery', 'tag=eq.:tga', ['tag'],
/// );
/// // [Notes.byTag: @PostgrestQuery names :tga, which is no parameter of
/// //  the method (its parameters: tag), ... leaves out the parameter
/// //  'tag': ...]
/// ```
List<String> postgrestQueryProblems(
  String where,
  String text,
  List<String> parameters,
) {
  final problems = <String>[];
  final used = <String>{};
  final source = text.startsWith('?') ? text.substring(1) : text;
  if (source.trim().isEmpty) {
    problems.add(
      'has no text: write the query parameters of the REST API, '
      'select=*&title=eq.:title',
    );
  } else {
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
      final names = _placeholders(key, pair.substring(equals + 1), problems);
      if (_namesColumns.contains(key.split('.').last)) {
        for (final name in names) {
          problems.add(
            'puts :$name in $key, which names columns: a parameter is a '
            'value (of a filter, limit, offset)',
          );
        }
      }
      used.addAll(names);
    }
  }
  final known = parameters.isEmpty
      ? 'it has none'
      : 'its parameters: ${parameters.join(', ')}';
  return [
    for (final problem in problems) '$where $problem',
    for (final name in used)
      if (!parameters.contains(name))
        '$where names :$name, which is no parameter of the method ($known)',
    for (final parameter in parameters)
      if (!used.contains(parameter)) _leftOut(where, parameter),
  ];
}

String _leftOut(String where, String parameter) =>
    "$where leaves out the parameter '$parameter': write :$parameter "
    'where its value goes, or remove the parameter';

// The parameters given once.
const _once = {'select', 'order', 'limit', 'offset'};

// The parameters whose values name columns.
const _namesColumns = {'select', 'order'};

final _name = RegExp('[A-Za-z_][A-Za-z0-9_]*');

// The parameters of [text], split at every `&` but one in quoted text
// inside brackets.
List<String> _split(String text) {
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

// The names of the method's parameters in [text], the value of [key]: a
// `:name` after the start of the value, a `.`, a `(`, a `{` or a `,`, out
// of quoted text. The brackets and quotes left open are added to
// [problems].
List<String> _placeholders(String key, String text, List<String> problems) {
  final names = <String>[];
  final open = <String>[];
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
    if (char == ':' && (index == 0 || '.({,'.contains(text[index - 1]))) {
      if (_name.matchAsPrefix(text, index + 1)?[0] case final name?) {
        names.add(name);
        index += name.length;
        continue;
      }
    }
    switch (char) {
      case '"' when open.isNotEmpty:
        quoted = true;
      case '(' || '{':
        open.add(char);
      case ')' || '}':
        final opening = char == ')' ? '(' : '{';
        if (open.isEmpty || open.last != opening) {
          problems.add('closes a "$opening" that is not open: $key=$text');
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
  return names;
}
