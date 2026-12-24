// Every public member of a package written in the framework's style has a
// doc comment (docs/framework-style.md, "Doc comments"). The analyzer's
// lint for it, `public_member_api_docs`, also asks every primary
// constructor for a comment of its own, which could only stand over a
// `this;` written to carry it; the class's comment is the constructor's. So
// the style switches that lint off, and this tool asks what it would,
// without that: tool/test/api_docs_test.dart holds the packages in the style
// to it.
//
//   dart run tool/api_docs.dart             # lib/ of the packages in the style
//   dart run tool/api_docs.dart lib/a.dart  # these files
//
// What needs a comment: a public class, mixin, enum, extension, extension
// type, typedef, function and variable of a library, and the public members
// of the public ones (methods, fields, other constructors, enum values,
// the fields a primary constructor declares). What needs none: a private
// name, a member that overrides (`@override`: the comment is where it was
// declared), a primary constructor and its `this` body.
import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/line_info.dart';

import 'styled_packages.dart';

void main(List<String> arguments) {
  final files = arguments.isEmpty
      ? styledSources(under: 'lib')
      : arguments.map(File.new).toList();
  final undocumented = [
    for (final file in files)
      for (final member in undocumentedMembers(file.readAsStringSync()))
        '  ${file.path}:${member.line}:${member.column}: ${member.name}',
  ];
  if (undocumented.isEmpty) {
    stdout.writeln('Every public member of ${files.length} files has a doc.');
    return;
  }
  stderr
    ..writeln('A public member has a doc comment (///):')
    ..writeln(undocumented.join('\n'));
  exitCode = 1;
}

/// A public member without a doc comment, and where its name is.
final class UndocumentedMember {
  /// The member [name], at [line] and [column] of its file (from 1).
  const UndocumentedMember(this.name, this.line, this.column);

  /// The member, with its type when it has one: `Point.x`.
  final String name;

  /// The line of the name, from 1.
  final int line;

  /// The column of the name, from 1.
  final int column;

  @override
  String toString() => '$line:$column: $name';
}

/// The public members of [source] that have no doc comment, in the order
/// they are written; none when it does not parse.
List<UndocumentedMember> undocumentedMembers(String source) {
  final parsed = parseString(
    content: source,
    featureSet: FeatureSet.latestLanguageVersion(),
    throwIfDiagnostics: false,
  );
  if (parsed.errors.isNotEmpty) {
    return const [];
  }
  final members = _Members(parsed.lineInfo);
  parsed.unit.declarations.forEach(members.ofLibrary);
  return members.undocumented;
}

final class _Members {
  _Members(this._lineInfo);

  final LineInfo _lineInfo;

  final undocumented = <UndocumentedMember>[];

  void ofLibrary(CompilationUnitMember declaration) {
    switch (declaration) {
      case ClassDeclaration(:final namePart, :final body):
        _ofType(declaration, namePart, body.members);
      case EnumDeclaration(:final namePart, :final body):
        if (_ofType(declaration, namePart, body.members)) {
          for (final constant in body.constants) {
            _check(constant, constant.name, namePart.typeName.lexeme);
          }
        }
      case ExtensionTypeDeclaration(:final namePart, :final body):
        _ofType(declaration, namePart, body.members);
      case MixinDeclaration(:final name, :final body):
        if (_check(declaration, name)) {
          _ofMembers(body.members, name.lexeme);
        }
      case ExtensionDeclaration(:final name?, :final body):
        if (_check(declaration, name)) {
          _ofMembers(body.members, name.lexeme);
        }
      case TypeAlias(:final name):
        _check(declaration, name);
      case FunctionDeclaration(:final name):
        _check(declaration, name);
      case TopLevelVariableDeclaration(:final variables):
        for (final variable in variables.variables) {
          _check(declaration, variable.name);
        }
      default:
        break;
    }
  }

  // Whether the type is public: its members are looked at then, and the
  // fields its primary constructor declares.
  bool _ofType(
    Declaration declaration,
    ClassNamePart namePart,
    List<ClassMember> members,
  ) {
    final name = namePart.typeName;
    if (!_check(declaration, name)) {
      return false;
    }
    if (namePart is PrimaryConstructorDeclaration) {
      for (final parameter in namePart.formalParameters.parameters) {
        final parameterName = parameter.name;
        if (parameterName != null && _declaresField(parameter)) {
          _check(parameter, parameterName, name.lexeme);
        }
      }
    }
    _ofMembers(members, name.lexeme);
    return true;
  }

  static bool _declaresField(FormalParameter parameter) =>
      parameter is! SuperFormalParameter &&
      parameter is! FieldFormalParameter &&
      (parameter.finalKeyword != null || parameter.varKeyword != null) &&
      !_overrides(parameter);

  static bool _overrides(AnnotatedNode member) =>
      member.metadata.any((annotation) => annotation.name.name == 'override');

  void _ofMembers(List<ClassMember> members, String typeName) {
    for (final member in members) {
      if (_overrides(member)) {
        continue;
      }
      switch (member) {
        case MethodDeclaration(:final name):
          _check(member, name, typeName);
        case FieldDeclaration(:final fields):
          for (final field in fields.variables) {
            _check(member, field.name, typeName);
          }
        case ConstructorDeclaration(:final name):
          _checkConstructor(member, name, typeName);
        default:
          break;
      }
    }
  }

  void _checkConstructor(
    ConstructorDeclaration constructor,
    Token? name,
    String typeName,
  ) {
    if (name != null) {
      _check(constructor, name, typeName);
    } else if (constructor.documentationComment == null) {
      _report(
        typeName,
        constructor.firstTokenAfterCommentAndMetadata,
        'the unnamed constructor of ',
      );
    }
  }

  // Whether [name] is public; reports it when [declaration] has no doc
  // comment.
  bool _check(AnnotatedNode declaration, Token name, [String? typeName]) {
    if (name.lexeme.startsWith('_')) {
      return false;
    }
    if (declaration.documentationComment == null) {
      _report(
        typeName == null ? name.lexeme : '$typeName.${name.lexeme}',
        name,
      );
    }
    return true;
  }

  void _report(String name, Token at, [String prefix = '']) {
    final location = _lineInfo.getLocation(at.offset);
    undocumented.add(
      UndocumentedMember(
        '$prefix$name',
        location.lineNumber,
        location.columnNumber,
      ),
    );
  }
}
