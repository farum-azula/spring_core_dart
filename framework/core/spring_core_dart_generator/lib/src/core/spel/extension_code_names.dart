// The names an EvaluationContextExtension class shows in its code, so that
// it needs no `@SpelContributes` for them: the literal its `extensionId`
// returns, and the literal keys of the map literals its `properties`,
// `functions` and (when it is no class the build can read) `rootObject`
// return.
//
// ```dart
// class TimeExtension extends EvaluationContextExtension {
//   @override
//   String get extensionId => 'time';
//
//   @override
//   Map<String, Object?> get properties => {'now': DateTime.now().toUtc()};
// }
// // ExtensionCodeNames: id 'time', properties {'now'}, functions {}
// ```
//
// A member whose value is not such a literal (`properties => _settings`,
// keys read from the configuration) is unknown: its names are what the
// class's `@SpelContributes` declares, or, without one, every name the build
// does not know may be one of them.

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:source_gen/source_gen.dart';

const TypeChecker _extensionBase = TypeChecker.typeNamedLiterally(
  'EvaluationContextExtension',
  inPackage: 'spring_core_dart',
);

/// What the code of an extension class shows of the names it gives: each
/// set is `null` when the member is overridden with a value that is not a
/// literal, empty when it is not overridden.
final class ExtensionCodeNames {
  /// The names of the class [element], read from its code.
  factory ExtensionCodeNames.of(InterfaceElement element) =>
      _known[element] ??= ExtensionCodeNames._read(element);

  ExtensionCodeNames._({
    required this.id,
    required this.properties,
    required this.functions,
    required this.rootKeys,
    required this.customizes,
    required this.overridesRoot,
  });

  factory ExtensionCodeNames._read(InterfaceElement element) {
    final members = _Members(element);
    final id = members.value('extensionId');
    return ExtensionCodeNames._(
      id: id is StringLiteral ? id.stringValue : null,
      properties: members.keys('properties'),
      functions: members.keys('functions'),
      rootKeys: members.keys('rootObject'),
      customizes: members.overrides('customize', method: true),
      overridesRoot: members.overrides('rootObject'),
    );
  }

  static final _known = Expando<ExtensionCodeNames>('extension code names');

  /// The literal `extensionId` returns; `null` when it is not a literal.
  final String? id;

  /// The keys of the map literal `properties` returns.
  final Set<String>? properties;

  /// The keys of the map literal `functions` returns.
  final Set<String>? functions;

  /// The keys of the map literal `rootObject` returns (a map's keys are
  /// properties of it).
  final Set<String>? rootKeys;

  /// Whether the class overrides `customize`, which may add any variable,
  /// and accessors for the members of the root object.
  final bool customizes;

  /// Whether the class overrides `rootObject`.
  final bool overridesRoot;
}

// The members of an extension class, as its source declares them (or the
// source of the class above it that overrides them).
final class _Members {
  _Members(this.element);

  final InterfaceElement element;

  // Whether a class below EvaluationContextExtension declares the getter
  // (or, when [method], the method) [name] the class has.
  bool overrides(String name, {bool method = false}) {
    final type = element.thisType;
    final member = method
        ? type.lookUpMethod(name, element.library)
        : type.lookUpGetter(name, element.library);
    final owner = member?.enclosingElement;
    return owner is InterfaceElement && !_extensionBase.isExactly(owner);
  }

  // The expression the getter (or field) [name] gives: what it returns,
  // when its body is one expression or one return; null when it is not
  // overridden or gives something else.
  Expression? value(String name) {
    if (!overrides(name)) {
      return null;
    }
    final getter = element.thisType.lookUpGetter(name, element.library);
    if (getter == null) {
      return null;
    }
    final fragment = getter.isOriginVariable
        ? getter.variable.firstFragment
        : getter.firstFragment;
    final offset = fragment.nameOffset;
    final source = fragment.libraryFragment?.source;
    if (offset == null || source == null) {
      return null;
    }
    final node = _declarationAt(source.contents.data, offset);
    return switch (node) {
      MethodDeclaration(body: ExpressionFunctionBody(:final expression)) =>
        expression,
      MethodDeclaration(
        body: BlockFunctionBody(
          block: Block(statements: [ReturnStatement(:final expression)]),
        ),
      ) =>
        expression,
      VariableDeclaration(:final initializer) => initializer,
      _ => null,
    };
  }

  // The literal keys of the map [name] gives: empty when it is not
  // overridden, null when it gives no map literal of literal keys.
  Set<String>? keys(String name) {
    if (!overrides(name)) {
      return const {};
    }
    final map = value(name);
    if (map is! SetOrMapLiteral) {
      return null;
    }
    final keys = <String>{};
    for (final element in map.elements) {
      if (element is! MapLiteralEntry) {
        return null;
      }
      final key = element.key;
      final text = key is StringLiteral ? key.stringValue : null;
      if (text == null) {
        return null;
      }
      keys.add(text);
    }
    return keys;
  }

  // The getter, method or variable declared at [offset] (its name) of
  // [source].
  static AstNode? _declarationAt(String source, int offset) {
    if (_units.length > 64 && !_units.containsKey(source)) {
      _units.clear();
    }
    final unit = _units[source] ??= parseString(
      content: source,
      throwIfDiagnostics: false,
    ).unit;
    for (final declaration in unit.declarations) {
      final members = switch (declaration) {
        ClassDeclaration(:final body) => switch (body) {
          BlockClassBody(:final members) => members,
          _ => const <ClassMember>[],
        },
        MixinDeclaration(:final body) => body.members,
        _ => const <ClassMember>[],
      };
      for (final member in members) {
        switch (member) {
          case MethodDeclaration(:final name) when name.offset == offset:
            return member;
          case FieldDeclaration(:final fields):
            for (final variable in fields.variables) {
              if (variable.name.offset == offset) {
                return variable;
              }
            }
          default:
        }
      }
    }
    return null;
  }

  // The sources parsed last, by their text: an extension's members are
  // read one after the other.
  static final _units = <String, CompilationUnit>{};
}
