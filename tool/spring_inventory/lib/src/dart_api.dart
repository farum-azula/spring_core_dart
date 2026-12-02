import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

/// A public type of the port: a class, mixin, enum, extension type or
/// typedef a package's public libraries export.
final class DartType {
  DartType(this.name, this.kind, this.package);

  final String name;
  final String kind;
  final String package;

  /// Its own members' names: constructors (named), methods, getters,
  /// setters, fields, enum values; private ones left out.
  final members = <String>{};

  /// The names of the types it extends, implements, mixes in or is on.
  final supertypes = <String>{};
}

/// The public API of the port's packages.
final class DartApi {
  final types = <String, List<DartType>>{};

  /// Top-level functions and variables, by name.
  final topLevel = <String>{};

  /// The members extensions add, by the name of the type they are on.
  final extensionMembers = <String, Set<String>>{};

  /// The property keys of every package's `lib/spring_gen/spring_metadata.json`.
  final propertyKeys = <String, Object?>{};

  /// The Dart type that names a Spring type in its documentation
  /// (`Spring (Java): \`HttpSecurity\``), by the Spring type's name as
  /// Java code writes it without its package (`Outer.Inner`).
  final springNames = <String, String>{};

  bool hasType(String name) => types.containsKey(name);

  /// The members of the types named [name], their supertypes' and those
  /// extensions add.
  Set<String> membersOf(String name) {
    final result = <String>{};
    final seen = <String>{};
    void collect(String type) {
      if (!seen.add(type)) {
        return;
      }
      result.addAll(extensionMembers[type] ?? const {});
      for (final declaration in types[type] ?? const <DartType>[]) {
        result.addAll(declaration.members);
        declaration.supertypes.forEach(collect);
      }
    }

    collect(name);
    return result;
  }
}

/// Reads the public API of [packages] (directories of Dart packages):
/// what the libraries outside `lib/src` and `lib/spring_gen` declare and
/// export from the same package (show and hide applied).
DartApi readDartApi(List<Directory> packages) {
  final api = DartApi();
  for (final package in packages) {
    _PackageReader(package, api).read();
    final metadata = File(
      '${package.path}/lib/spring_gen/spring_metadata.json',
    );
    if (metadata.existsSync()) {
      final document =
          jsonDecode(metadata.readAsStringSync()) as Map<String, Object?>;
      for (final property
          in (document['properties'] as List<Object?>? ?? const [])
              .cast<Map<String, Object?>>()) {
        api.propertyKeys[property['name']! as String] = property['default'];
      }
    }
  }
  return api;
}

final class _Library {
  _Library(this.path);

  final String path;
  final declarations = <String, CompilationUnitMember>{};
  final exports = <ExportDirective>[];
}

final class _PackageReader {
  _PackageReader(this.package, this.api)
    : name = _packageName(package),
      lib = '${package.path}/lib';

  final Directory package;
  final DartApi api;
  final String name;
  final String lib;
  final _libraries = <String, _Library?>{};
  final _exported = <String, Map<String, CompilationUnitMember>>{};

  static String _packageName(Directory package) {
    final pubspec = File('${package.path}/pubspec.yaml').readAsStringSync();
    return RegExp(
      r'^name:\s*(\S+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1)!;
  }

  void read() {
    final root = Directory(lib);
    if (!root.existsSync()) {
      return;
    }
    final public = [
      for (final entity in root.listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            !entity.path.startsWith('$lib/src/') &&
            !entity.path.startsWith('$lib/spring_gen/'))
          entity.path,
    ]..sort();
    final declared = <String, CompilationUnitMember>{};
    for (final path in public) {
      declared.addAll(_exportedBy(path, {}));
    }
    for (final MapEntry(key: typeName, value: declaration)
        in declared.entries) {
      _add(typeName, declaration);
    }
  }

  void _add(String typeName, CompilationUnitMember declaration) {
    if (declaration is! FunctionDeclaration &&
        declaration is! TopLevelVariableDeclaration &&
        declaration is! ExtensionDeclaration) {
      for (final comment in [
        declaration.documentationComment,
        for (final member in _bodyMembers(declaration))
          member.documentationComment,
      ]) {
        for (final name in springNamesIn(_text(comment))) {
          api.springNames.putIfAbsent(name, () => typeName);
        }
      }
    }
    switch (declaration) {
      case ClassDeclaration():
        final type = DartType(typeName, 'class', name);
        final part = declaration.namePart;
        if (part is PrimaryConstructorDeclaration) {
          _parameters(part.formalParameters, type.members);
        }
        _supertypes(
          type.supertypes,
          extendsClause: declaration.extendsClause,
          withClause: declaration.withClause,
          implementsClause: declaration.implementsClause,
        );
        _classMembers(declaration.body, type.members);
        _register(type);
      case MixinDeclaration():
        final type = DartType(typeName, 'mixin', name);
        _supertypes(
          type.supertypes,
          implementsClause: declaration.implementsClause,
        );
        for (final on
            in declaration.onClause?.superclassConstraints ??
                const <NamedType>[]) {
          type.supertypes.add(on.name.lexeme);
        }
        _classMembers(declaration.body, type.members);
        _register(type);
      case EnumDeclaration():
        final type = DartType(typeName, 'enum', name);
        _supertypes(
          type.supertypes,
          withClause: declaration.withClause,
          implementsClause: declaration.implementsClause,
        );
        for (final constant in declaration.body.constants) {
          type.members.add(constant.name.lexeme);
        }
        _members(declaration.body.members, type.members);
        _register(type);
      case ExtensionTypeDeclaration():
        final type = DartType(typeName, 'extension type', name);
        if (declaration.namePart case final PrimaryConstructorDeclaration p) {
          _parameters(p.formalParameters, type.members);
        }
        _supertypes(
          type.supertypes,
          implementsClause: declaration.implementsClause,
        );
        _classMembers(declaration.body, type.members);
        _register(type);
      case ClassTypeAlias():
        final type = DartType(typeName, 'class', name)
          ..supertypes.add(declaration.superclass.name.lexeme);
        _supertypes(
          type.supertypes,
          withClause: declaration.withClause,
          implementsClause: declaration.implementsClause,
        );
        _register(type);
      case GenericTypeAlias():
        final type = DartType(typeName, 'typedef', name);
        final aliased = declaration.type;
        if (aliased is NamedType) {
          type.supertypes.add(aliased.name.lexeme);
        }
        _register(type);
      case ExtensionDeclaration():
        final on = declaration.onClause?.extendedType;
        if (on is NamedType) {
          final members = api.extensionMembers.putIfAbsent(
            on.name.lexeme,
            () => <String>{},
          );
          _classMembers(declaration.body, members);
        }
      case FunctionDeclaration() || TopLevelVariableDeclaration():
        api.topLevel.add(typeName);
      default:
        break;
    }
  }

  static String _text(Comment? comment) =>
      comment?.tokens.map((token) => token.lexeme).join('\n') ?? '';

  static Iterable<AnnotatedNode> _bodyMembers(CompilationUnitMember node) {
    final body = switch (node) {
      ClassDeclaration(:final body) ||
      MixinDeclaration(:final body) ||
      ExtensionTypeDeclaration(:final body) => body,
      _ => null,
    };
    if (body is BlockClassBody) {
      return body.members;
    }
    if (node is EnumDeclaration) {
      return node.body.members;
    }
    return const [];
  }

  void _register(DartType type) =>
      api.types.putIfAbsent(type.name, () => []).add(type);

  static void _supertypes(
    Set<String> into, {
    ExtendsClause? extendsClause,
    WithClause? withClause,
    ImplementsClause? implementsClause,
  }) {
    if (extendsClause != null) {
      into.add(extendsClause.superclass.name.lexeme);
    }
    for (final type in withClause?.mixinTypes ?? const <NamedType>[]) {
      into.add(type.name.lexeme);
    }
    for (final type in implementsClause?.interfaces ?? const <NamedType>[]) {
      into.add(type.name.lexeme);
    }
  }

  static void _parameters(FormalParameterList parameters, Set<String> into) {
    for (final parameter in parameters.parameters) {
      final name = parameter.name?.lexeme;
      if (name != null && !name.startsWith('_')) {
        into.add(name);
      }
    }
  }

  static void _classMembers(ClassBody body, Set<String> into) {
    if (body is BlockClassBody) {
      _members(body.members, into);
    }
  }

  static void _members(Iterable<ClassMember> members, Set<String> into) {
    for (final member in members) {
      switch (member) {
        case MethodDeclaration(:final name, isOperator: false):
          if (!name.lexeme.startsWith('_')) {
            into.add(name.lexeme);
          }
        case FieldDeclaration(:final fields):
          for (final variable in fields.variables) {
            if (!variable.name.lexeme.startsWith('_')) {
              into.add(variable.name.lexeme);
            }
          }
        case ConstructorDeclaration(:final name?):
          if (!name.lexeme.startsWith('_')) {
            into.add(name.lexeme);
          }
        default:
          break;
      }
    }
  }

  /// The public declarations [path] exports: its own and its parts', and
  /// those of the libraries of this package it exports.
  Map<String, CompilationUnitMember> _exportedBy(
    String path,
    Set<String> visiting,
  ) {
    if (_exported[path] case final done?) {
      return done;
    }
    if (!visiting.add(path)) {
      return const {};
    }
    final library = _library(path);
    if (library == null) {
      return const {};
    }
    final result = {...library.declarations};
    for (final export in library.exports) {
      final target = _resolve(path, export.uri.stringValue);
      if (target == null) {
        continue;
      }
      final names = _exportedBy(target, visiting);
      result.addAll({
        for (final MapEntry(:key, :value) in names.entries)
          if (_combinatorsAllow(export.combinators, key)) key: value,
      });
    }
    visiting.remove(path);
    return _exported[path] = result;
  }

  static bool _combinatorsAllow(List<Combinator> combinators, String name) {
    for (final combinator in combinators) {
      switch (combinator) {
        case ShowCombinator(:final shownNames):
          if (!shownNames.any((shown) => shown.name == name)) {
            return false;
          }
        case HideCombinator(:final hiddenNames):
          if (hiddenNames.any((hidden) => hidden.name == name)) {
            return false;
          }
      }
    }
    return true;
  }

  /// The file of [uri] from [from], when it is in this package.
  String? _resolve(String from, String? uri) {
    if (uri == null) {
      return null;
    }
    if (uri.startsWith('package:')) {
      final prefix = 'package:$name/';
      return uri.startsWith(prefix)
          ? '$lib/${uri.substring(prefix.length)}'
          : null;
    }
    if (uri.startsWith('dart:')) {
      return null;
    }
    return File(from).parent.uri.resolve(uri).toFilePath();
  }

  _Library? _library(String path) {
    if (_libraries.containsKey(path)) {
      return _libraries[path];
    }
    final file = File(path);
    if (!file.existsSync()) {
      return _libraries[path] = null;
    }
    final library = _Library(path);
    final unit = _parse(path);
    _declarations(unit, library);
    for (final directive in unit.directives) {
      switch (directive) {
        case ExportDirective():
          library.exports.add(directive);
        case PartDirective(:final uri):
          final part = _resolve(path, uri.stringValue);
          if (part != null && File(part).existsSync()) {
            _declarations(_parse(part), library);
          }
        default:
          break;
      }
    }
    return _libraries[path] = library;
  }

  static CompilationUnit _parse(String path) => parseFile(
    path: path,
    featureSet: FeatureSet.latestLanguageVersion(),
    throwIfDiagnostics: false,
  ).unit;

  static void _declarations(CompilationUnit unit, _Library library) {
    for (final declaration in unit.declarations) {
      for (final name in _names(declaration)) {
        if (!name.startsWith('_')) {
          library.declarations[name] = declaration;
        }
      }
    }
  }

  static List<String> _names(CompilationUnitMember declaration) =>
      switch (declaration) {
        ClassDeclaration(:final namePart) => [namePart.typeName.lexeme],
        EnumDeclaration(:final namePart) => [namePart.typeName.lexeme],
        ExtensionTypeDeclaration(:final namePart) => [
          namePart.typeName.lexeme,
        ],
        MixinDeclaration(:final name) => [name.lexeme],
        ClassTypeAlias(:final name) => [name.lexeme],
        GenericTypeAlias(:final name) => [name.lexeme],
        // An unnamed extension is private to its library.
        ExtensionDeclaration(:final name?) => [name.lexeme],
        FunctionDeclaration(:final name) => [name.lexeme],
        TopLevelVariableDeclaration(:final variables) => [
          for (final variable in variables.variables) variable.name.lexeme,
        ],
        _ => const [],
      };
}

/// The Spring types a documentation comment names after `(Java):`
/// (`Spring (Java): \`HttpSecurity\``, `Spring AI (Java): the MCP Java
/// SDK's \`McpSchema.Tool\``): every name in backticks up to the end of
/// the paragraph, as Java code writes it (`Outer.Inner`), with its package
/// when the comment gives one (`java.security.Principal`); members
/// (`Type.method`, `Type#method`) give their type. A paragraph that
/// starts with `none` (`Spring (Java): none; ...`) names nothing the type
/// stands for.
Iterable<String> springNamesIn(String comment) sync* {
  final text = comment.replaceAll(RegExp(r'^\s*///? ?', multiLine: true), '');
  for (final marker in RegExp(r'\(Java\):').allMatches(text)) {
    var paragraph = text.substring(marker.end);
    final end = RegExp(r'\n\s*\n|```').firstMatch(paragraph);
    if (end != null) {
      paragraph = paragraph.substring(0, end.start);
    }
    if (paragraph.trimLeft().toLowerCase().startsWith('none')) {
      continue;
    }
    for (final span in RegExp('`([^`]+)`').allMatches(paragraph)) {
      final match =
          RegExp(
            r'^((?:[a-z][\w]*\.)*)([A-Z]\w*(?:\.[A-Z]\w*)*)',
          ).firstMatch(
            span.group(1)!.replaceAll(RegExp(r'\s+'), '').replaceAll('#', '.'),
          );
      if (match != null) {
        yield '${match.group(1)}${match.group(2)}';
      }
    }
  }
}
