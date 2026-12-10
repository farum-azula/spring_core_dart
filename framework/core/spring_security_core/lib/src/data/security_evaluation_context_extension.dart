import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_security_core/src/context/security_context.dart';
import 'package:spring_security_core/src/core/authentication.dart';
import 'package:spring_security_core/src/method/expression_handler.dart';

/// What the SpEL of repository queries reads the current user with: the
/// names of `@PreAuthorize` (`principal`, `authentication`,
/// `hasRole('ADMIN')`, `hasAuthority('SCOPE_read')`, `isAuthenticated()`
/// and the other functions) in the `:#{...}` of a `@Query`, or of a store's
/// own query such as `@PostgrestQuery`.
///
/// ```dart
/// @Query('select * from notes where owner = :#{authentication?.name}')
/// Future<List<Note>> findMine();
/// ```
///
/// With spring_boot_starter_data in the application, the build makes it
/// one of the data starter's `EvaluationContextExtension`s, the bean
/// `securityEvaluationContextExtension` (a bean of that name replaces it),
/// and checks and compiles the expressions that use it; without
/// spring_boot_starter_data nothing uses it. The [rootObject] is created
/// for each evaluation and reads the user of the security context of that
/// call when an expression first needs it: no user is kept from one call
/// to the next.
///
/// The functions answer as in `@PreAuthorize`: [expressionHandler] is the
/// application's `MethodSecurityExpressionHandler`, with its role
/// hierarchy, permission evaluator and role prefix, and the
/// `SecurityExpressionContextCustomizer` beans make more classes readable
/// (the application's principal: `principal.tenant`).
///
/// Spring (Java): `SecurityEvaluationContextExtension` of
/// `org.springframework.security.data.repository.query`, whose root is a
/// `SecurityExpressionRoot`, registered by Spring Boot's
/// `SecurityDataConfiguration`. Spring Boot's uses the default role
/// hierarchy, permission evaluator and role prefix; here the beans
/// `@PreAuthorize` uses apply.
class SecurityEvaluationContextExtension {
  /// The extension whose roots [expressionHandler] creates; [authentication],
  /// when given, is the user of every evaluation instead of the security
  /// context's.
  SecurityEvaluationContextExtension(
    this.expressionHandler, {
    this.authentication,
  });

  /// Creates the root of each evaluation, and makes its members readable.
  final MethodSecurityExpressionHandler expressionHandler;

  /// The user of every evaluation; `null` (the default) for the one of the
  /// security context of each call.
  final Authentication? authentication;

  /// `security`: `security.principal` is the `principal` of this
  /// extension, whatever another extension has.
  String get extensionId => 'security';

  /// None: the user is a member of the [rootObject].
  Map<String, Object?> get properties => const {};

  /// None: the functions are the methods of the [rootObject].
  Map<String, Object> get functions => const {};

  /// A new root for one evaluation: its `authentication` is the
  /// [authentication] given, else the one of the security context, read
  /// when an expression first needs it.
  MethodSecurityExpressionRoot get rootObject =>
      expressionHandler.createRoot(_authentication);

  Authentication? _authentication() =>
      authentication ?? SecurityContextHolder.getContext().authentication;

  /// Makes the members of the [rootObject], of authentications, users and
  /// authorities readable in [context], and runs the customizers of the
  /// [expressionHandler].
  void customize(StandardEvaluationContext context) =>
      expressionHandler.customizeEvaluationContext(context);
}
