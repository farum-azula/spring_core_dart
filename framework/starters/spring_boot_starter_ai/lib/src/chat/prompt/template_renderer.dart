/// Fills the variables of a template: the user and system text of a
/// `ChatClient`, a `PromptTemplate`, an advisor's own prompt.
///
/// Spring AI (Java): `TemplateRenderer` (a
/// `BiFunction<String, Map<String, Object>, String>`).
abstract interface class TemplateRenderer {
  /// [template] with its variables replaced by [variables].
  String render(String template, Map<String, Object?> variables);
}

/// What a renderer does with a variable of the template that no value
/// fills.
///
/// Spring AI (Java): `ValidationMode` of `StTemplateRenderer`.
enum TemplateValidation {
  /// Fail with a `StateError` naming the variables (the default).
  fail,

  /// Leave the placeholder as it is.
  keep,
}

/// The default renderer: `{name}` placeholders, the delimiters being
/// [start] and [end]; `\{` is a literal `{` (and `\}` a `}`).
///
/// Only substitution: Spring's renderer is StringTemplate, whose other
/// syntax (conditions, loops) none of Spring AI's own templates uses and
/// which is not ported.
///
/// ```dart
/// // 'Books about space' for 'space'.
/// String booksAbout(String topic) =>
///     const StTemplateRenderer().render('Books about {topic}', {
///       'topic': topic,
///     });
///
/// // 'Hello, Ann!' for 'Ann'.
/// String greeting(String name) => const StTemplateRenderer(
///   start: '<',
///   end: '>',
/// ).render('Hello, <name>!', {'name': name});
/// ```
///
/// Spring AI (Java): `StTemplateRenderer` (`startDelimiterToken`,
/// `endDelimiterToken`, `validationMode`).
final class StTemplateRenderer implements TemplateRenderer {
  /// A renderer of `{name}` placeholders, or of [start]`name`[end].
  const StTemplateRenderer({
    this.start = '{',
    this.end = '}',
    this.validation = TemplateValidation.fail,
  });

  /// The character a placeholder starts with.
  final String start;

  /// The character a placeholder ends with.
  final String end;

  /// What happens to a placeholder no value fills.
  final TemplateValidation validation;

  @override
  String render(String template, Map<String, Object?> variables) {
    final out = StringBuffer();
    final missing = <String>{};
    var i = 0;
    while (i < template.length) {
      final char = template[i];
      if (char == r'\' &&
          i + 1 < template.length &&
          (template[i + 1] == start || template[i + 1] == end)) {
        out.write(template[i + 1]);
        i += 2;
        continue;
      }
      if (char == start) {
        final close = template.indexOf(end, i + 1);
        final name = close < 0 ? '' : template.substring(i + 1, close);
        if (_identifier.hasMatch(name)) {
          if (variables.containsKey(name)) {
            out.write(variables[name] ?? '');
          } else {
            missing.add(name);
            out.write(template.substring(i, close + 1));
          }
          i = close + 1;
          continue;
        }
      }
      out.write(char);
      i++;
    }
    if (missing.isNotEmpty && validation == TemplateValidation.fail) {
      throw StateError(
        'The template has variables no value fills: ${missing.join(', ')}',
      );
    }
    return out.toString();
  }

  static final _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_.]*$');
}

/// A renderer that changes nothing: the text goes to the model as it is.
///
/// Spring AI (Java): `NoOpTemplateRenderer`.
final class NoOpTemplateRenderer implements TemplateRenderer {
  /// The renderer.
  const NoOpTemplateRenderer();

  @override
  String render(String template, Map<String, Object?> variables) => template;
}
