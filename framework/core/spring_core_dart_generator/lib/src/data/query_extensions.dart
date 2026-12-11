// The extensions of the SpEL of repository queries (spring_core_dart's
// `EvaluationContextExtension`) that the build compiles through: those a
// package the application reaches registers as a bean of its own, Spring
// Security's above all (spring_security_core's auto-configuration). The
// build compiles the expressions that use them, and lists the ids each
// method reads, which the starter's startup checks look for; an expression
// that uses one the application does not have is a build error naming the
// package that gives it. The names of the application's other extensions
// are left to the interpreter (`SpelContributions`).
//
// Which extension answers a name several give depends on the order of the
// beans, which the build does not know: the compiled code reads the root
// object through `SpelInput.extensionFor`, which throws, so that the
// interpreter answers, when Spring Data's lookup may read the name
// elsewhere.
//
// ```dart
// // @Query('select * from notes where owner = :#{authentication?.name}')
// expressions: [
//   (input) =>
//       (input.extensionFor('authentication', 'security').rootObject
//               as MethodSecurityExpressionRoot)
//           .authentication
//           ?.name,
// ],
// extensionIds: const {'security'},
// ```

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:build/build.dart';
import 'package:code_builder/code_builder.dart'
    show Expression, literalNum, literalString, literalTrue;
import 'package:spring_core_dart_generator/src/core/spel/spel_compiler.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_declarations.dart';
import 'package:spring_core_dart_generator/src/data/query_extension_descriptions.dart';

export 'package:spring_core_dart_generator/src/data/query_extension_descriptions.dart';

/// An extension a module's queries have, with the class of its root and
/// the members its `@SpelMembers` lets expressions use.
final class QueryExtension {
  /// [description] with its root class [rootType], whose [members] the
  /// build compiles and whose [interpreted] names it leaves to the
  /// interpreter.
  const QueryExtension(
    this.description,
    this.rootType, {
    this.members = const {},
    this.interpreted = const {},
  });

  /// What the build knows of the extension.
  final QueryExtensionDescription description;

  /// The class of the root object.
  final InterfaceType rootType;

  /// The members of the root the build compiles.
  final Set<String> members;

  /// The names of the root the interpreter answers (a function of any
  /// number of arguments, an alias).
  final Set<String> interpreted;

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
    if (root is! ClassElement) {
      return null;
    }
    final policy = SpelMemberPolicy.on(root);
    return QueryExtension(
      description,
      root.thisType,
      members: policy?.compiled ?? const {},
      interpreted: policy?.interpreted ?? const {},
    );
  }
}

/// What the queries of a module see besides the arguments, the beans and
/// the environment: the extensions the build compiles through, and what
/// the application's other extensions add.
final class QueryExtensions {
  /// [known] extensions; [added] what the others add (their names are left
  /// to the interpreter).
  QueryExtensions(this.known, {SpelContributions? added})
    : added = added ?? SpelContributions.none;

  /// None at all.
  static final none = QueryExtensions(const []);

  /// The extensions the build compiles through, in the order of their
  /// beans.
  final List<QueryExtension> known;

  /// What the application's other extensions add: the expressions that use
  /// one of their names are interpreted, and when one may add names the
  /// build cannot see, so are those that use a name nothing gives.
  final SpelContributions added;

  /// [known], with what the other extensions add.
  QueryExtensions withAdded(SpelContributions added) =>
      QueryExtensions(known, added: added);

  /// The classes of the root objects of [known].
  List<InterfaceType> get roots => [
    for (final extension in known) extension.rootType,
  ];

  /// The extensions as the SpEL compiler sees them: [input] is the
  /// `SpelInput` of the call, and [cast] writes the root object as its
  /// class. The root object of each member is read through
  /// `input.extensionFor(name, id)`, which checks Spring Data's order.
  List<SpelExtension> spel(
    Expression input,
    Expression Function(Expression value, DartType type) cast,
  ) => [
    for (final extension in known)
      SpelExtension(
        extension.description.id,
        extension.rootType,
        (member) => cast(
          input
              .property('extensionFor')
              .call(
                [
                  literalString(member.name, raw: true),
                  literalString(extension.description.id, raw: true),
                ],
                {
                  if (member.arguments case final arguments?)
                    'arguments': literalNum(arguments),
                  if (member.qualified) 'qualified': literalTrue,
                },
              )
              .property('rootObject'),
          extension.rootType,
        ),
        members: extension.members,
        interpreted: extension.interpreted,
      ),
  ];

  /// The problem of the bare name [name] that nothing gives: the package
  /// whose extension would, when the build knows one; else null.
  String? missing(String name) {
    for (final description in queryExtensionDescriptions) {
      if (description.gives(name) &&
          !known.any((extension) => extension.description == description)) {
        return description.problemOf(name);
      }
    }
    return null;
  }
}

/// The extensions of [queryExtensionDescriptions] whose package is among
/// [packages] (those the application reaches), as their libraries declare
/// them; none when [packages] is unknown.
Future<List<QueryExtension>> reachedQueryExtensions(
  BuildStep buildStep,
  Set<String>? packages,
) async => [
  for (final description in queryExtensionDescriptions)
    if (packages?.contains(description.package) ?? false)
      ?await QueryExtension.resolve(buildStep, description),
];
