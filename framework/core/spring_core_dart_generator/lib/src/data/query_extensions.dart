// The extensions of the SpEL of repository queries (Spring Data's
// `EvaluationContextExtension`) that the build knows: those another package
// contributes through the glue the data part writes when the application
// reaches both packages (driver_glue.dart), Spring Security's above all.
// The build compiles the expressions that use them; an expression that uses
// one the application does not have is a build error naming the package
// that gives it.
//
// ```dart
// // @Query('select * from notes where owner = :#{authentication?.name}')
// expressions: [
//   (arguments, context) =>
//       (context.extension('security').rootObject
//               as MethodSecurityExpressionRoot)
//           .authentication
//           ?.name,
// ],
// ```

import 'dart:convert';

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:build/build.dart';
import 'package:code_builder/code_builder.dart' show Expression, literalString;
import 'package:spring_core_dart_generator/src/core/spel/spel_compiler.dart';

/// What the build knows of an extension of the queries' SpEL that a
/// package contributes: its id, the class of its root object, and which
/// members of the root an expression may use.
final class QueryExtensionDescription {
  /// The extension [id], whose root is [rootClass] of [rootLibrary].
  const QueryExtensionDescription({
    required this.id,
    required this.rootLibrary,
    required this.rootClass,
    required this.members,
    required this.interpreted,
    required this.missing,
  });

  /// The extension's id (`security`): `security.principal`.
  final String id;

  /// The library that declares [rootClass].
  final String rootLibrary;

  /// The class of the root object the extension gives each evaluation.
  final String rootClass;

  /// The members of the root an expression may use that the build
  /// compiles through [rootClass].
  final Set<String> members;

  /// The members the interpreter gives the root that the build leaves to
  /// it: the functions of any number of arguments (`hasAnyRole('A', 'B')`).
  final Set<String> interpreted;

  /// What the build says of a name of the extension the application lacks,
  /// after the name.
  final String missing;

  /// Whether [name] is the extension's id or one of its members.
  bool names(String name) =>
      name == id || members.contains(name) || interpreted.contains(name);
}

/// Spring Security's `SecurityEvaluationContextExtension` of
/// spring_security_core: the members of the `@PreAuthorize` root.
const securityQueryExtension = QueryExtensionDescription(
  id: 'security',
  rootLibrary:
      'package:spring_security_core/src/method/expression_handler.dart',
  rootClass: 'MethodSecurityExpressionRoot',
  members: {
    'authentication',
    'principal',
    'hasRole',
    'hasAuthority',
    'isAuthenticated',
    'isFullyAuthenticated',
    'isAnonymous',
    'isRememberMe',
  },
  interpreted: {
    'hasAnyRole',
    'hasAllRoles',
    'hasAnyAuthority',
    'hasAllAuthorities',
    'hasPermission',
    'permitAll',
    'denyAll',
  },
  missing:
      "is Spring Security's: its SecurityEvaluationContextExtension gives "
      'query expressions authentication, principal and the functions of '
      '@PreAuthorize. Add spring_security_core to the dependencies of the '
      'package (spring_boot_starter_security brings it)',
);

/// Every extension the build knows.
const List<QueryExtensionDescription> queryExtensionDescriptions = [
  securityQueryExtension,
];

/// An extension a module's queries have, with the class of its root.
final class QueryExtension {
  /// [description] with its root class [rootType].
  const QueryExtension(this.description, this.rootType);

  /// What the build knows of the extension.
  final QueryExtensionDescription description;

  /// The class of the root object.
  final InterfaceType rootType;

  /// The extension of [description] as the package's library declares it,
  /// or null when the library or its class is not there.
  static Future<QueryExtension?> resolve(
    BuildStep buildStep,
    QueryExtensionDescription description,
  ) async {
    final id = AssetId.resolve(Uri.parse(description.rootLibrary));
    if (!await buildStep.canRead(id) ||
        !await buildStep.resolver.isLibrary(id)) {
      return null;
    }
    final library = await buildStep.resolver.libraryFor(id);
    final root = library.exportNamespace.definedNames2[description.rootClass];
    return root is ClassElement
        ? QueryExtension(description, root.thisType)
        : null;
  }
}

/// What the queries of a module see besides the arguments, the beans and
/// the environment: the extensions the build knows the application has,
/// and whether it has others.
final class QueryExtensions {
  /// [known] extensions; [others] when the application has extensions the
  /// build does not know (its own, a library's).
  const QueryExtensions(this.known, {this.others = false});

  /// None at all.
  static const none = QueryExtensions([]);

  /// The extensions the build knows the application has, in the order of
  /// their beans.
  final List<QueryExtension> known;

  /// Whether other extensions may give bare names: the expressions that use
  /// a name no known extension has are interpreted, not refused.
  final bool others;

  /// [known], with [others] said.
  QueryExtensions withOthers({required bool others}) =>
      QueryExtensions(known, others: others);

  /// The extensions as the SpEL compiler sees them: [context] is the
  /// `QueryExpressionContext`, and [cast] writes the root object as its
  /// class.
  List<SpelExtension> spel(
    Expression context,
    Expression Function(Expression value, DartType type) cast,
  ) => [
    for (final extension in known)
      SpelExtension(
        extension.description.id,
        SpelBinding(
          extension.rootType,
          cast(
            context
                .property('extension')
                .call([literalString(extension.description.id, raw: true)])
                .property('rootObject'),
            extension.rootType,
          ),
        ),
        members: extension.description.members,
        interpreted: extension.description.interpreted,
      ),
  ];

  /// The problem of the bare name [name] that nothing gives: the package
  /// whose extension would, when the build knows one; else null.
  String? missing(String name) {
    for (final description in queryExtensionDescriptions) {
      if (description.names(name) &&
          !known.any((extension) => extension.description == description)) {
        return "'$name' ${description.missing}";
      }
    }
    return null;
  }
}

/// Whether one of [packages] (those the application reaches) registers an
/// `EvaluationContextExtension` bean of its own, as its
/// `spring_metadata.json` says: the names it gives are left to the
/// interpreter. `false` when [packages] is unknown.
Future<bool> packagesDeclareQueryExtensions(
  BuildStep buildStep,
  Set<String>? packages,
) async {
  for (final package in packages ?? const <String>{}) {
    final id = AssetId(package, 'lib/spring_gen/spring_metadata.json');
    if (!await buildStep.canRead(id)) {
      continue;
    }
    try {
      final json = jsonDecode(await buildStep.readAsString(id));
      if (json case {'beans': final List<Object?> beans}) {
        for (final bean in beans) {
          if (bean case {'types': final List<Object?> types}
              when types.contains('EvaluationContextExtension')) {
            return true;
          }
        }
      }
    } on FormatException {
      continue;
    }
  }
  return false;
}
