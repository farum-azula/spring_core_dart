import 'package:spring_core_dart/src/expression/ast.dart';

/// A name an expression reads of its root object itself: `name`,
/// `method(...)`, `#root.name`. The names `EvaluationContextExtension`s
/// give an expression are such names.
final class SpelRootName {
  /// The name [name] at [position] of the expression; [arguments] for a
  /// method, and [member] when the expression reads a member of its value
  /// right after it.
  const SpelRootName(
    this.name,
    this.position, {
    this.arguments,
    this.member,
  });

  /// The name.
  final String name;

  /// The offset of the name in the expression text.
  final int position;

  /// The number of arguments of a method; `null` for a property.
  final int? arguments;

  /// The member read of the name's value right after it: `principal` of
  /// `security.principal`, `hasRole` of `security.hasRole('A')`.
  final String? member;

  /// Whether the name is a method's.
  bool get isMethod => arguments != null;
}

/// The names [node] reads of the expression's root itself, in the order of
/// the text: not a name read of another value (the `b` of `a.b`,
/// `#book.name`), nor one inside a selection or a projection, which is
/// read of each element; an unquoted name that indexes (`[name]`) or is
/// the key of an inline map stays out too, as it may be a key.
List<SpelRootName> spelRootNames(SpelNode node) {
  final found = <SpelRootName>[];
  _visit(node, found, onRoot: true, inScope: true);
  return found;
}

// Adds to [found] the root names of [node]: [onRoot] says whether the
// node is read of the root, [inScope] whether the arguments of the calls
// in it are (they see the scope root, which a selection or a projection
// makes each element).
void _visit(
  SpelNode node,
  List<SpelRootName> found, {
  required bool onRoot,
  required bool inScope,
  String? member,
}) {
  void visit(SpelNode child, {bool? root, bool? scope}) => _visit(
    child,
    found,
    onRoot: root ?? onRoot,
    inScope: scope ?? inScope,
  );

  void arguments(List<SpelNode> nodes) {
    for (final argument in nodes) {
      visit(argument, root: inScope);
    }
  }

  // A literal, a variable, a type or a bean reads no name of the root.
  switch (node) {
    case PropertyOrFieldReference(:final name):
      if (onRoot) {
        found.add(SpelRootName(name, node.start, member: member));
      }
    case MethodReference(:final name, arguments: final nodes):
      if (onRoot) {
        found.add(
          SpelRootName(
            name,
            node.start,
            arguments: nodes.length,
            member: member,
          ),
        );
      }
      arguments(nodes);
    case FunctionReference(arguments: final nodes):
      arguments(nodes);
    case ConstructorReference(
      arguments: final nodes,
      :final dimensions,
      :final initializer,
    ):
      arguments(nodes);
      for (final dimension in dimensions ?? const <SpelNode?>[]) {
        if (dimension != null) {
          visit(dimension);
        }
      }
      if (initializer != null) {
        visit(initializer);
      }
    case CompoundExpression(:final children):
      var root = onRoot;
      for (final (index, child) in children.indexed) {
        final next = index + 1 < children.length ? children[index + 1] : null;
        _visit(
          child,
          found,
          onRoot: root,
          inScope: inScope,
          member: switch (next) {
            PropertyOrFieldReference(:final name) => name,
            MethodReference(:final name) => name,
            _ => null,
          },
        );
        root = switch (child) {
          VariableReference(name: 'root') => true,
          VariableReference(name: 'this') => root,
          _ => false,
        };
      }
    case Indexer(:final index):
      // The index is read of the root; an unquoted name may be a key.
      if (index is! PropertyOrFieldReference) {
        visit(index, root: true);
      }
    case Selection(:final condition):
      visit(condition, root: false, scope: false);
    case Projection(:final expression):
      visit(expression, root: false, scope: false);
    case BinaryOperator(:final left, :final right):
      visit(left);
      visit(right);
    case UnaryOperator(:final operand):
      visit(operand);
    case Ternary(:final condition, :final whenTrue, :final whenFalse):
      visit(condition);
      visit(whenTrue);
      visit(whenFalse);
    case Elvis(:final value, :final fallback):
      visit(value);
      visit(fallback);
    case Assign(:final target, :final value):
      visit(target);
      visit(value);
    case IncDec(:final target):
      visit(target);
    case InlineList(:final items):
      items.forEach(visit);
    case InlineMap(:final entries):
      for (final (key, value) in entries) {
        if (key is! PropertyOrFieldReference) {
          visit(key);
        }
        visit(value);
      }
  }
}
