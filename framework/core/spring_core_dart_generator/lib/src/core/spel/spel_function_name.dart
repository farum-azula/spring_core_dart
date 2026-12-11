// The name of the generated function of a compiled SpEL expression, made
// of the words of the expression so that the generated code reads as what
// it does.
//
// ```dart
// spelFunctionName("hasRole('ADMIN')"); // spelHasRoleAdmin
// spelFunctionName('#isbn');            // spelIsbn
// spelFunctionName('1 + 2');            // spelExpression
// ```

final _word = RegExp('[A-Za-z][A-Za-z0-9]*');

/// `spel` and the first words of [expression], each capitalized (a word in
/// capitals written as a name: `ADMIN` is `Admin`), at most five of them;
/// `spelExpression` when it has none.
String spelFunctionName(String expression) {
  final words = [
    for (final match in _word.allMatches(expression).take(5))
      _capitalized(match[0]!),
  ];
  return 'spel${words.isEmpty ? 'Expression' : words.join()}';
}

String _capitalized(String word) {
  final shaped = word == word.toUpperCase() ? word.toLowerCase() : word;
  return '${shaped[0].toUpperCase()}${shaped.substring(1)}';
}
