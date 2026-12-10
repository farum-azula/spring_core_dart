// What the build knows of the extensions of the queries' SpEL, without the
// analyzer: their ids, names and packages, and what the build says of a
// name whose package the application lacks. The language server reports
// the same problem with it (query_syntax.dart exports it).

/// What the build knows of an extension of the queries' SpEL that a
/// package registers: its id and the class of its root object, whose
/// `@SpelMembers` says which members an expression may use.
final class QueryExtensionDescription {
  /// The extension [id] of [package], whose root is [rootClass] of
  /// [rootLibrary].
  const QueryExtensionDescription({
    required this.id,
    required this.package,
    required this.rootLibrary,
    required this.rootClass,
    required this.names,
    required this.missing,
    this.callerNames = const {},
  });

  /// The extension's id (`security`): `security.principal`.
  final String id;

  /// The package whose auto-configuration registers the extension's bean.
  final String package;

  /// The library that declares [rootClass].
  final String rootLibrary;

  /// The class of the root object the extension gives each evaluation.
  final String rootClass;

  /// The names the extension gives, which the build recognizes when the
  /// application does not reach the package (its `@SpelMembers` cannot be
  /// read then): a query that uses one is told which package to add.
  final Set<String> names;

  /// What the build says of a name of the extension the application lacks,
  /// after the name.
  final String missing;

  /// The names that say who calls (`authentication`, `principal`), when
  /// the extension's names depend on the user who calls: a cached query
  /// that reads one of them needs a cache key that reads one of them too,
  /// and one that reads any other name of the extension (`hasRole`) a key
  /// that reads a name of the extension. Empty for an extension whose
  /// names are the same for every user.
  final Set<String> callerNames;

  /// Whether [name] is the extension's id or one of its names.
  bool gives(String name) => name == id || names.contains(name);

  /// The problem of [name], one of the extension's, in an application
  /// without [package].
  String problemOf(String name) => "'$name' $missing";
}

/// Spring Security's `SecurityEvaluationContextExtension` of
/// spring_security_core: the members of the `@PreAuthorize` root.
const securityQueryExtension = QueryExtensionDescription(
  id: 'security',
  package: 'spring_security_core',
  rootLibrary:
      'package:spring_security_core/src/method/expression_handler.dart',
  rootClass: 'MethodSecurityExpressionRoot',
  names: {
    'authentication',
    'principal',
    'hasRole',
    'hasAuthority',
    'hasAnyRole',
    'hasAllRoles',
    'hasAnyAuthority',
    'hasAllAuthorities',
    'hasPermission',
    'isAuthenticated',
    'isFullyAuthenticated',
    'isAnonymous',
    'isRememberMe',
    'permitAll',
    'denyAll',
  },
  missing:
      "is Spring Security's: its SecurityEvaluationContextExtension gives "
      'query expressions authentication, principal and the functions of '
      '@PreAuthorize. Add spring_security_core to the dependencies of the '
      'package (spring_boot_starter_security brings it)',
  callerNames: {'authentication', 'principal'},
);

/// Every extension the build knows.
const List<QueryExtensionDescription> queryExtensionDescriptions = [
  securityQueryExtension,
];
