import 'package:analyzer/dart/ast/ast.dart';
import 'package:dart_spring_language_server/src/dart_index.dart';
import 'package:dart_spring_language_server/src/diagnostics/problem.dart';
import 'package:dart_spring_language_server/src/project_model.dart';
import 'package:dart_spring_language_server/src/strings/roles/security_expressions.dart';
import 'package:dart_spring_language_server/src/strings/string_context.dart';
import 'package:dart_spring_language_server/src/strings/string_role.dart';

/// The names of the roots of the framework's expressions, which an
/// `EvaluationContextExtension` must not give: by the expressions they are
/// names of.
final Map<String, Set<String>> reservedSpelNames = {
  "Spring Security's method security expressions": {...securityNames.keys},
  "the cache annotations' expressions (CacheExpressionRoot)": const {
    'method',
    'methodName',
    'args',
    'target',
    'targetClass',
    'caches',
  },
};

/// A name of `@SpelContributes(names: {...})` on an extension of the
/// expressions: one of a root of the framework's expressions
/// ([reservedSpelNames]) is an error, as the build reports it (and, for
/// method security, the start). One that another extension of the
/// workspace declares too is a warning: an expression that reads it bare
/// is refused, by the build when it knows both, else at the start or at
/// the evaluation, whatever the order of the beans.
final class SpelContributesRole extends StringRole {
  /// The role, over [model].
  const SpelContributesRole(this.model);

  /// What the workspace knows.
  final ProjectModel model;

  // Whether [string] is an element of `names:` of `@SpelContributes`.
  static bool _claims(StringContext string) {
    final set = string.literal.parent;
    final named = set?.parent;
    return set is SetOrMapLiteral &&
        named is NamedArgument &&
        named.name.lexeme == 'names' &&
        switch (named.parent?.parent) {
          final Annotation annotation =>
            annotationName(annotation) == 'SpelContributes',
          _ => false,
        };
  }

  @override
  void problems(StringContext string, List<Problem> problems) {
    if (!_claims(string)) {
      return;
    }
    final name = string.value;
    for (final MapEntry(key: expressions, value: names)
        in reservedSpelNames.entries) {
      if (!names.contains(name)) {
        continue;
      }
      problems.add(
        Problem(
          model.locations.rangeOf(
            string.file,
            string.contentStart,
            string.contentEnd,
          ),
          "'$name' is a name of $expressions: an "
          'EvaluationContextExtension must not shadow it, and the build '
          'fails. Rename it in the extension.',
          error: true,
        ),
      );
    }
    final own = string.literal.thisOrAncestorOfType<ClassDeclaration>();
    final others = [
      for (final info in model.classes.allClasses)
        if (info.declaration != own &&
            info.annotations.any(
              (annotation) => declaredNames(annotation).contains(name),
            ))
          info.name,
    ]..sort();
    if (others.isEmpty) {
      return;
    }
    problems.add(
      Problem(
        model.locations.rangeOf(
          string.file,
          string.contentStart,
          string.contentEnd,
        ),
        "'$name' is given by ${others.join(', ')} too: an expression that "
        'reads it bare is refused, whatever the order of the beans (the '
        'build fails when it knows both). Read it by the id of the '
        'extension it means (<id>.$name), listed among the names of the '
        "extension's @SpelContributes.",
      ),
    );
  }

  /// The names [annotation] declares when it is `@SpelContributes`
  /// (`names: {...}`); none for another annotation.
  static Set<String> declaredNames(Annotation annotation) {
    if (annotationName(annotation) != 'SpelContributes') {
      return const {};
    }
    final names = namedArgument(annotation, 'names');
    return {
      if (names is SetOrMapLiteral)
        for (final element in names.elements)
          if (element is Expression) ?stringValue(element),
    };
  }
}
