import 'package:analyzer/dart/ast/ast.dart';
import 'package:dart_spring_language_server/src/dart_index.dart';
import 'package:dart_spring_language_server/src/project_model.dart';
import 'package:dart_spring_language_server/src/strings/roles/spel_contributes_role.dart';
import 'package:spring_core_dart_generator/query_syntax.dart';

/// The names the `EvaluationContextExtension` beans of the packages an
/// application may depend on give, by package: Spring Security's (as the
/// build describes it for the queries) and the Telegram starter's.
final Map<String, Set<String>> dependencySpelNames = {
  for (final description in queryExtensionDescriptions)
    description.package: {description.id, ...description.names},
  'spring_boot_starter_telegram': const {'isChatAdmin'},
};

/// The names a getter of an extension gives by what it returns, as the
/// build infers them: by the getter's name.
const Map<String, Iterable<String> Function(Expression?)> _getterNames = {
  'extensionId': _literal,
  'properties': _keys,
  'functions': _keys,
  'rootObject': _keys,
};

Iterable<String> _literal(Expression? value) => [?stringValue(value)];

Iterable<String> _keys(Expression? value) => [
  if (value is SetOrMapLiteral)
    for (final element in value.elements)
      if (element is MapLiteralEntry) ?stringValue(element.key),
];

/// The names an expression of a file can read because an
/// `EvaluationContextExtension` gives them: those of the extensions its
/// package's dependencies register ([dependencySpelNames]), and those of
/// the extension classes of the workspace, as the build infers them: the
/// literal `extensionId`, the literal keys of `properties`, `functions`
/// and `rootObject`, and `@SpelContributes(names: {...})`.
final class SpelExtensionNames {
  /// The names, over [model].
  const SpelExtensionNames(this.model);

  /// What the workspace knows.
  final ProjectModel model;

  /// The names an expression of the file [path] can read through an
  /// extension.
  Set<String> of(String path) {
    final packages = model.metadataFor(path).packageRoots;
    final classes = model.classes;
    return {
      for (final MapEntry(key: package, value: names)
          in dependencySpelNames.entries)
        if (packages.containsKey(package)) ...names,
      for (final info in classes.allClasses)
        if (info.supertypes.isNotEmpty &&
            classes
                .supertypesOf(info.name)
                .contains('EvaluationContextExtension'))
          ..._given(info.declaration),
    };
  }

  static Iterable<String> _given(ClassDeclaration declaration) sync* {
    for (final annotation in declaration.metadata) {
      yield* SpelContributesRole.spelContributedNames(annotation);
    }
    for (final member in declaration.body.members) {
      if (member is! MethodDeclaration || !member.isGetter) {
        continue;
      }
      if (_getterNames[member.name.lexeme] case final names?) {
        yield* names(_returned(member.body));
      }
    }
  }

  // The expression a getter's [body] returns, when it is one.
  static Expression? _returned(FunctionBody body) => switch (body) {
    final ExpressionFunctionBody body => body.expression,
    BlockFunctionBody(block: Block(statements: [final ReturnStatement only])) =>
      only.expression,
    _ => null,
  };
}
