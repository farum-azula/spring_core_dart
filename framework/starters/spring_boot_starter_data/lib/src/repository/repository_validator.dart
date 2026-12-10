import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/repository/query/query_method.dart';
import 'package:spring_boot_starter_data/src/repository/query/store_query_method.dart';

/// Checks a repository as the `RepositoryFactory` creates it, beside the
/// factory's own checks: the problems it finds are reported with theirs,
/// and stop the start with them.
///
/// The factory runs every bean of this type, in the order of the beans.
/// The starter's startup checks add [QueryExtensionValidator].
abstract interface class RepositoryValidator {
  /// The problems of the repository [typeName], whose `@Query` methods are
  /// [queries] and whose methods with a store's own query are
  /// [storeQueries], with the [extensions] its expressions are given.
  Iterable<String> validate(
    String typeName, {
    required List<QueryMethod> queries,
    required List<StoreQueryMethod> storeQueries,
    required List<EvaluationContextExtension> extensions,
  });
}

/// Fails the start of an application whose compiled query expressions read
/// an `EvaluationContextExtension` it does not have: the build compiled
/// `:#{authentication?.name}` through Spring Security's extension (the id
/// `security`), and no bean of that id is there.
///
/// Without it, such an expression fails at its call, and the interpreter's
/// error is the answer. It is one of the startup checks of the starter,
/// in the build by `spring.main.startup-checks.enabled`.
///
/// ```dart
/// RepositoryFactory(
///   mappingContext: mappingContext,
///   converter: converter,
///   validators: const [QueryExtensionValidator()],
/// );
/// ```
final class QueryExtensionValidator implements RepositoryValidator {
  /// The stateless check.
  const QueryExtensionValidator();

  @override
  Iterable<String> validate(
    String typeName, {
    required List<QueryMethod> queries,
    required List<StoreQueryMethod> storeQueries,
    required List<EvaluationContextExtension> extensions,
  }) {
    final ids = {for (final extension in extensions) extension.extensionId};
    return [
      for (final (name, needed) in [
        for (final method in queries) (method.name, method.extensionIds),
        for (final method in storeQueries) (method.name, method.extensionIds),
      ])
        for (final id in needed)
          if (!ids.contains(id)) _missing(typeName, name, id, ids),
    ];
  }

  static String _missing(
    String typeName,
    String method,
    String id,
    Set<String> ids,
  ) {
    final have = ids.isEmpty ? 'none' : (ids.toList()..sort()).join(', ');
    return '$typeName.$method: its compiled expressions read the '
        'EvaluationContextExtension "$id", which the application does not '
        'have (its extensions: $have). Add the package whose bean it is '
        '(spring_security_core registers "security"), or give the '
        'RepositoryFactory the extension';
  }
}
