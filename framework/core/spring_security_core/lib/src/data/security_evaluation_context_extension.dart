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
/// The auto-configuration registers it as the bean
/// `securityEvaluationContextExtension` (a bean of that name replaces it):
/// every place that applies the extensions (the queries, the cache
/// annotations, the rate limit keys) then reads the user, and the build
/// checks and compiles the expressions that use it. Method security does
/// not apply it: its root already has these names. The [rootObject] is
/// created for each evaluation and reads the user of the security context
/// of that call when an expression first needs it: no user is kept from
/// one call to the next.
///
/// The functions answer as in `@PreAuthorize`: [expressionHandler] is the
/// application's `MethodSecurityExpressionHandler`, with its role
/// hierarchy and permission evaluator, role prefix and extensions.
///
/// Spring (Java): `SecurityEvaluationContextExtension` of
/// `org.springframework.security.data.repository.query`, whose root is a
/// `SecurityExpressionRoot`, registered by Spring Boot's
/// `SecurityDataConfiguration`. Spring Boot's uses the default role
/// hierarchy, permission evaluator and role prefix; here the beans
/// `@PreAuthorize` uses apply.
// Its names are those of the declared type of rootObject; its customize
// reads members the build knows (their classes' @SpelMembers).
@SpelContributes()
class SecurityEvaluationContextExtension extends EvaluationContextExtension {
  /// The extension whose roots the handler [expressionHandler] gives
  /// creates (asked when an expression first needs it: the handler applies
  /// the other extensions, so it is made after them); [authentication],
  /// when given, is the user of every evaluation instead of the security
  /// context's.
  SecurityEvaluationContextExtension(
    MethodSecurityExpressionHandler Function() expressionHandler, {
    this.authentication,
  }) : _expressionHandler = expressionHandler;

  final MethodSecurityExpressionHandler Function() _expressionHandler;

  /// Creates the root of each evaluation, and makes its members readable.
  late final MethodSecurityExpressionHandler expressionHandler =
      _expressionHandler();

  /// The user of every evaluation; `null` (the default) for the one of the
  /// security context of each call.
  final Authentication? authentication;

  /// `security`: `security.principal` is the `principal` of this
  /// extension, whatever another extension has.
  @override
  String get extensionId => 'security';

  /// A new root for one evaluation: its `authentication` is the
  /// [authentication] given, else the one of the security context, read
  /// when an expression first needs it.
  @override
  MethodSecurityExpressionRoot get rootObject =>
      expressionHandler.createRoot(_authentication);

  Authentication? _authentication() =>
      authentication ?? SecurityContextHolder.getContext().authentication;

  /// Makes the members of the [rootObject], of authentications, users and
  /// authorities readable in [context].
  @override
  void customize(StandardEvaluationContext context) =>
      expressionHandler.customizeEvaluationContext(context);
}
