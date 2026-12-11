import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';

/// A field a type declares, as the syntax shows it: a variable of a field
/// declaration (`final String title;`) or a declaring parameter of its
/// primary constructor (`class const Point(final int x)`, also named,
/// `required` and annotated: `{@Id() required final String code}`).
final class ClassField {
  /// A field called [name] of [type], with [metadata].
  const ClassField({
    required this.name,
    required this.type,
    required this.metadata,
    this.initializer,
    this.isStatic = false,
    this.isConst = false,
  });

  /// The name's token: its lexeme and where it is.
  final Token name;

  /// The declared type; `null` when none is written.
  final TypeAnnotation? type;

  /// The annotations: of the field declaration, or of the declaring
  /// parameter.
  final List<Annotation> metadata;

  /// The value it starts with: the variable's initializer, or the declaring
  /// parameter's default value.
  final Expression? initializer;

  /// Whether it is a static field.
  final bool isStatic;

  /// Whether it is a `const` field.
  final bool isConst;
}

/// The fields of a type with the name part [namePart] and the body
/// [members]: the declaring parameters of a primary constructor first, then
/// the field declarations, in order.
///
/// A declaring parameter has `final` or `var` (`this.x` and `super.x`
/// parameters declare nothing); with [allParameters] every parameter
/// declares one, as the representation of an extension type does.
Iterable<ClassField> classFields(
  ClassNamePart? namePart,
  Iterable<ClassMember> members, {
  bool allParameters = false,
}) sync* {
  if (namePart is PrimaryConstructorDeclaration) {
    for (final parameter in namePart.formalParameters.parameters) {
      final name = parameter.name;
      if (name == null ||
          !allParameters &&
              (parameter is SuperFormalParameter ||
                  parameter is FieldFormalParameter ||
                  parameter.constFinalOrVarKeyword == null)) {
        continue;
      }
      yield ClassField(
        name: name,
        type: parameter.type,
        metadata: parameter.metadata,
        initializer: parameter.defaultClause?.value,
      );
    }
  }
  for (final member in members) {
    if (member is FieldDeclaration) {
      for (final variable in member.fields.variables) {
        yield ClassField(
          name: variable.name,
          type: member.fields.type,
          metadata: member.metadata,
          initializer: variable.initializer,
          isStatic: member.isStatic,
          isConst: member.fields.isConst,
        );
      }
    }
  }
}

/// The fields of the class [declaration], as [classFields] lists them.
Iterable<ClassField> fieldsOfClass(ClassDeclaration declaration) =>
    classFields(declaration.namePart, declaration.body.members);
