import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// The content change kinds of the application's own: the
/// `ContentTransitions.register('name', ...)` calls of a source text, for
/// the `contentTransitions` of `spring_metadata.json` (the editor then
/// takes `motion.content-change: name`).
abstract final class ContentTransitionScan {
  /// The calls in [text], with the 1-based line of each. The text is read
  /// as syntax (nothing is resolved), so a name that is no string literal
  /// is not found.
  static List<({String name, int line})> scan(String text) {
    if (!text.contains('ContentTransitions')) {
      return const [];
    }
    final parsed = parseString(content: text, throwIfDiagnostics: false);
    final visitor = _RegisterCalls();
    parsed.unit.accept(visitor);
    return [
      for (final (name, offset) in visitor.found)
        (name: name, line: parsed.lineInfo.getLocation(offset).lineNumber),
    ];
  }
}

final class _RegisterCalls extends RecursiveAstVisitor<void> {
  final found = <(String, int)>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'register' &&
        _isContentTransitions(node.target)) {
      if (node.argumentList.arguments.firstOrNull case StringLiteral(
        :final stringValue?,
      )) {
        found.add((stringValue, node.offset));
      }
    }
    super.visitMethodInvocation(node);
  }

  static bool _isContentTransitions(Expression? target) => switch (target) {
    SimpleIdentifier(:final name) => name == 'ContentTransitions',
    PrefixedIdentifier(:final identifier) =>
      identifier.name == 'ContentTransitions',
    _ => false,
  };
}
