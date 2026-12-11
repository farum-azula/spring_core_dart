// The annotations of the current user's parameters, shared by every
// kind of handler (a web controller's, a bot's): the security starters
// resolve them for their own handlers.

/// Marks a controller parameter that receives the principal of the
/// current user: the `UserDetails` of a password login, the `Jwt` of a
/// bearer token, or your own principal class.
///
/// It saves reading `SecurityContextHolder` in every handler. The
/// parameter is `null` when there is no user, when the user is anonymous,
/// or when the principal is not of the parameter's type; with
/// [errorOnInvalidType] a wrong type is an error instead.
///
/// A non-nullable parameter cannot take `null`, where Spring passes it
/// anyway, so the resolver refuses the call instead: with no user, an
/// anonymous user or no principal it throws
/// `AuthenticationCredentialsNotFoundException` (a `401`, or the login
/// page for a browser), and with a principal of another type it throws
/// `AccessDeniedException` (a `403`). It happens before method security
/// runs, so `@PreAuthorize` next to a non-nullable parameter answers an
/// anonymous caller with a `401`, as a rule of the filter chain does.
///
/// ```dart
/// // `/me` requires a login, so the user is never null here.
/// @GetMapping('/me')
/// String me(@AuthenticationPrincipal() UserDetails user) => user.username;
///
/// // A resource server: the decoded token.
/// @GetMapping('/tenant')
/// String tenant(@AuthenticationPrincipal() Jwt jwt) =>
///     jwt.getClaimAsString('tenant') ?? '';
/// ```
///
/// Spring (Java):
/// ```java
/// @GetMapping("/me")
/// String me(@AuthenticationPrincipal UserDetails user) {
///   return user.getUsername();
/// }
/// ```
class AuthenticationPrincipal {
  /// Marks the parameter; [errorOnInvalidType] makes a principal of
  /// another type fail the request instead of giving `null`.
  const AuthenticationPrincipal({this.errorOnInvalidType = false});

  /// Whether a principal that is not of the parameter's type throws a
  /// [StateError] (failing the request) rather than giving `null`;
  /// `false` by default.
  final bool errorOnInvalidType;
}

/// Marks a controller parameter that receives the current
/// `SecurityContext`, even when its authentication is anonymous or
/// missing.
///
/// Use it when the handler needs the context itself; for the user,
/// prefer an `Authentication` parameter or [AuthenticationPrincipal].
///
/// ```dart
/// @GetMapping('/whoami')
/// String whoami(@CurrentSecurityContext() SecurityContext context) =>
///     context.authentication?.name ?? '';
/// ```
///
/// Spring (Java): `@CurrentSecurityContext SecurityContext context`.
class CurrentSecurityContext {
  /// Marks the parameter.
  const CurrentSecurityContext();
}
