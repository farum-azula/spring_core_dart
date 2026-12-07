import 'dart:async';

import 'package:spring_security_core/src/core/authentication.dart';
import 'package:spring_security_core/src/core/authority.dart';
import 'package:spring_security_core/src/core/exceptions.dart';

/// The answer of an access check: granted or not.
///
/// An [AuthorizationManager] returns one. Implement it only to carry more
/// facts about a decision; otherwise return an [AuthorizationDecision].
///
/// Spring (Java): `AuthorizationResult`.
abstract interface class AuthorizationResult {
  /// `true` lets the request or call through; `false` denies it.
  bool get isGranted;
}

/// The usual [AuthorizationResult]: a plain yes or no.
///
/// ```dart
/// return AuthorizationDecision(order.owner == user.name);
/// ```
///
/// Spring (Java): `AuthorizationDecision`.
class AuthorizationDecision implements AuthorizationResult {
  /// Grants when [isGranted] is `true`, denies otherwise.
  const AuthorizationDecision(this.isGranted);

  /// The shared "granted" decision.
  static const granted = AuthorizationDecision(true);

  /// The shared "denied" decision.
  static const denied = AuthorizationDecision(false);

  @override
  final bool isGranted;

  @override
  // The text names the actual class, subclasses included, like Java's
  // getClass().getName().
  // ignore: no_runtimetype_tostring
  String toString() => '$runtimeType [granted=$isGranted]';
}

/// An [AuthorizationDecision] of a role or authority check that also says
/// which authorities it was about, for logs and error pages.
///
/// [AuthorityAuthorizationManager] returns it with the authorities it
/// looked for, and [AllAuthoritiesAuthorizationManager] with those the user
/// was missing.
///
/// Spring (Java): `AuthorityAuthorizationDecision`.
class AuthorityAuthorizationDecision extends AuthorizationDecision {
  /// A decision, granted or not, of a check for [authorities].
  const AuthorityAuthorizationDecision(super.isGranted, this.authorities);

  /// The authority names of the check, such as `ROLE_ADMIN`: for an any-of
  /// check those it looked for (any one of them grants access), for an
  /// all-of check those the user did not have (empty when granted).
  final List<String> authorities;

  @override
  String toString() =>
      // The text names the actual class, subclasses included, like Java's
      // getClass().getName().
      // ignore: no_runtimetype_tostring
      '$runtimeType [granted=$isGranted, authorities=$authorities]';
}

/// The [AccessDeniedException] thrown when an access check says no; it
/// carries the [result] that denied.
///
/// Method security and the web starter's request rules throw it. A web
/// request that fails with it is answered 403, or asked to log in (401 or
/// a redirect) when the user is anonymous. Catch [AccessDeniedException]
/// rather than this class unless you need the [result].
///
/// Spring (Java): `AuthorizationDeniedException`.
class AuthorizationDeniedException extends AccessDeniedException {
  /// A denial with a log [message] and the [result] that denied.
  AuthorizationDeniedException(super.message, this.result);

  /// The decision that denied; [AuthorizationDecision.denied] when the
  /// check abstained.
  final AuthorizationResult result;
}

/// An access check: given the current user and the thing being accessed,
/// of type [T], it decides whether access is granted.
///
/// Every rule of the web starter is one: `hasRole('ADMIN')`,
/// `authenticated()` and `permitAll()` in `authorizeHttpRequests` build
/// the managers of this file, with `RequestAuthorizationContext` as [T].
/// Write your own when a rule cannot be said with roles, for example "only
/// the user named in the path", and pass it to `access(...)`.
///
/// ```dart
/// // Only the user named in the path may use /users/{name}/**.
/// final class SameUser
///     implements AuthorizationManager<RequestAuthorizationContext> {
///   const SameUser();
///
///   @override
///   AuthorizationResult authorize(
///     Authentication? Function() authentication,
///     RequestAuthorizationContext context,
///   ) {
///     final user = authentication();
///     // Anonymous users have a name too ('anonymousUser'): check first.
///     return AuthorizationDecision(
///       const AuthenticationTrustResolverImpl().isAuthenticated(user) &&
///           user!.name == context.variables['name'],
///     );
///   }
/// }
///
/// // In the SecurityFilterChain bean:
/// http.authorizeHttpRequests((auth) => auth
///     .requestMatchers('/users/{name}/**').access(const SameUser())
///     .anyRequest().authenticated());
/// ```
///
/// Spring (Java):
/// ```java
/// http.authorizeHttpRequests(auth -> auth
///     .requestMatchers("/users/{name}/**").access((authentication, context) ->
///         new AuthorizationDecision(
///             authentication.get().getName()
///                 .equals(context.getVariables().get("name"))))
///     .anyRequest().authenticated());
/// ```
abstract interface class AuthorizationManager<T> {
  /// Decides whether the current user may access [object].
  ///
  /// [authentication] returns the current user. Call it only when the
  /// decision needs the user, so rules like `permitAll()` cost nothing.
  /// When there is no authentication at all, the web starter's filter and
  /// method security make it throw an
  /// `AuthenticationCredentialsNotFoundException`, which asks the client to
  /// log in.
  ///
  /// Return `null` to abstain. The caller treats an abstention like a
  /// denial (fail closed), except inside [AuthorizationManagers]
  /// combinations.
  FutureOr<AuthorizationResult?> authorize(
    Authentication? Function() authentication,
    T object,
  );
}

/// Asks [manager] about [object] and throws an
/// [AuthorizationDeniedException] unless it granted access.
///
/// An abstention (`null`) denies too: when nothing says yes, the answer is
/// no. Use it to enforce a manager in your own code.
///
/// Spring (Java): `AuthorizationManager.verify`.
Future<void> verifyAuthorization<T>(
  AuthorizationManager<T> manager,
  Authentication? Function() authentication,
  T object,
) async {
  final result = await manager.authorize(authentication, object);
  if (result == null || !result.isGranted) {
    throw AuthorizationDeniedException(
      'Access Denied',
      result ?? AuthorizationDecision.denied,
    );
  }
}

/// Tells what kind of login an [Authentication] is: anonymous,
/// "remember me", or a real one.
///
/// An anonymous user has an [Authentication] whose `isAuthenticated` flag
/// is `true`, so that flag alone cannot tell a logged-in user. Rules such
/// as `authenticated()` and `isAnonymous()` ask this resolver. Use
/// [AuthenticationTrustResolverImpl] in your own checks.
///
/// Spring (Java): `AuthenticationTrustResolver`.
abstract interface class AuthenticationTrustResolver {
  /// Whether [authentication] is an anonymous user, one who has not
  /// logged in.
  bool isAnonymous(Authentication? authentication);

  /// Whether [authentication] comes from a "remember me" cookie rather
  /// than a login in this session.
  bool isRememberMe(Authentication? authentication);

  /// Whether [authentication] is a real login: present, authenticated and
  /// not anonymous.
  bool isAuthenticated(Authentication? authentication);

  /// Whether [authentication] is a real login made in this session, not
  /// restored from a "remember me" cookie.
  bool isFullyAuthenticated(Authentication? authentication);
}

/// The standard [AuthenticationTrustResolver]: an
/// [AnonymousAuthenticationToken] is anonymous, everything else that is
/// authenticated is a real login.
///
/// There is no "remember me" login in these packages, so [isRememberMe]
/// is always `false` and [isFullyAuthenticated] equals [isAuthenticated].
///
/// Spring (Java): `AuthenticationTrustResolverImpl`.
final class AuthenticationTrustResolverImpl
    implements AuthenticationTrustResolver {
  /// The stateless resolver.
  const AuthenticationTrustResolverImpl();

  @override
  bool isAnonymous(Authentication? authentication) =>
      authentication is AnonymousAuthenticationToken;

  @override
  bool isRememberMe(Authentication? authentication) => false;

  @override
  bool isAuthenticated(Authentication? authentication) =>
      authentication != null &&
      authentication.isAuthenticated &&
      !isAnonymous(authentication);

  @override
  bool isFullyAuthenticated(Authentication? authentication) =>
      isAuthenticated(authentication) && !isRememberMe(authentication);
}

/// The rule that a role includes others, such as "an admin can do all a
/// staff member can".
///
/// Without one, a check for `ROLE_STAFF` fails for a user who only has
/// `ROLE_ADMIN`, so every rule would have to list both. Declare a
/// [RoleHierarchyImpl] bean and the role and authority checks (web rules,
/// `hasRole` and `hasAuthority` in expressions, `@Secured`,
/// `@RolesAllowed`) use the expanded authorities. A rule only adds: it
/// never works backwards, and the login kind checks (`isAuthenticated()`,
/// `authenticated()`) do not look at it.
///
/// Spring (Java): `RoleHierarchy`.
abstract interface class RoleHierarchy {
  /// [authorities] plus every authority they imply, directly or through
  /// other roles.
  List<GrantedAuthority> getReachableGrantedAuthorities(
    Iterable<GrantedAuthority> authorities,
  );
}

/// The [RoleHierarchy] used when the application declares none: every
/// role is only itself.
///
/// Spring (Java): `NullRoleHierarchy`.
final class NullRoleHierarchy implements RoleHierarchy {
  /// The hierarchy that adds nothing.
  const NullRoleHierarchy();

  @override
  List<GrantedAuthority> getReachableGrantedAuthorities(
    Iterable<GrantedAuthority> authorities,
  ) => List.of(authorities);
}

/// A [RoleHierarchy] written as text, one rule per line:
/// `ROLE_ADMIN > ROLE_STAFF` means an admin also has every authority of
/// staff.
///
/// The rules chain: with `ROLE_ADMIN > ROLE_STAFF` and
/// `ROLE_STAFF > ROLE_USER`, an admin is also a user. The names are any
/// authorities, compared exactly (case-sensitive), so a role can also
/// bring permissions that are no roles: `ROLE_ADMIN > books:write`. A rule
/// only works one way: `books:write` gives nobody `ROLE_ADMIN`. Declare it
/// as a bean to make it apply everywhere.
///
/// ```dart
/// @Bean()
/// RoleHierarchy roleHierarchy() => RoleHierarchyImpl.fromHierarchy('''
///   ROLE_ADMIN > ROLE_STAFF
///   ROLE_STAFF > ROLE_USER
/// ''');
///
/// // The same, rule by rule; the builder adds the prefix to every name.
/// @Bean()
/// RoleHierarchy roleHierarchy() => RoleHierarchyImpl.withDefaultRolePrefix()
///     .role('ADMIN').implies(['STAFF'])
///     .role('STAFF').implies(['USER'])
///     .build();
/// ```
///
/// Spring (Java):
/// ```java
/// @Bean
/// static RoleHierarchy roleHierarchy() {
///   return RoleHierarchyImpl.fromHierarchy("""
///       ROLE_ADMIN > ROLE_STAFF
///       ROLE_STAFF > ROLE_USER
///       """);
/// }
///
/// @Bean
/// static RoleHierarchy roleHierarchy() {
///   return RoleHierarchyImpl.withDefaultRolePrefix()
///       .role("ADMIN").implies("STAFF")
///       .role("STAFF").implies("USER")
///       .build();
/// }
/// ```
final class RoleHierarchyImpl implements RoleHierarchy {
  RoleHierarchyImpl._(Map<String, Set<String>> direct)
    : _reachable = _reachableFrom(direct);

  /// Parses [hierarchy]: one `A > B` or `A > B > C` rule per line, with
  /// full authority names (`ROLE_ADMIN`, not `ADMIN`) and a space or tab on
  /// each side of every `>`; blank lines are skipped.
  ///
  /// Throws an [ArgumentError] for a line that is not such a rule, and for
  /// a cycle (`A > B` and `B > A`, or `A > A`).
  ///
  /// Spring (Java): `RoleHierarchyImpl.fromHierarchy`. Spring skips a line
  /// it cannot read without a word, also `ROLE_A>ROLE_B` (no spaces, so no
  /// rule); here such a line fails the start instead of being ignored.
  factory RoleHierarchyImpl.fromHierarchy(String hierarchy) {
    final direct = <String, Set<String>>{};
    for (final raw in hierarchy.split('\n')) {
      final line = _javaTrim(raw);
      if (line.isEmpty) {
        continue;
      }
      final roles = line.split(_arrow);
      if (roles.length < 2 ||
          roles.any((role) => role.isEmpty || role.contains('>'))) {
        throw ArgumentError(
          'Invalid role hierarchy line: $line (write "ROLE_A > ROLE_B", '
          'with a space on each side of ">")',
        );
      }
      for (var i = 0; i + 1 < roles.length; i++) {
        (direct[roles[i]] ??= {}).add(roles[i + 1]);
      }
    }
    return RoleHierarchyImpl._(direct);
  }

  /// A [RoleHierarchyBuilder] that puts `ROLE_` before every role it is
  /// given: `role('ADMIN').implies(['USER'])` is `ROLE_ADMIN > ROLE_USER`.
  ///
  /// Spring (Java): `RoleHierarchyImpl.withDefaultRolePrefix()`.
  static RoleHierarchyBuilder withDefaultRolePrefix() =>
      withRolePrefix('ROLE_');

  /// A [RoleHierarchyBuilder] that puts [rolePrefix] before every role it
  /// is given; `''` keeps the names as written, for rules between
  /// authorities that are no roles (`books:write`).
  ///
  /// Spring (Java): `RoleHierarchyImpl.withRolePrefix(rolePrefix)`.
  static RoleHierarchyBuilder withRolePrefix(String rolePrefix) =>
      RoleHierarchyBuilder._(rolePrefix);

  // ` > `, with Java's whitespace (`\s`) around it, as Spring splits.
  static final _arrow = RegExp(r'[ \t\n\x0B\f\r]+>[ \t\n\x0B\f\r]+');

  // Java's String.trim(): every character up to U+0020 off both ends.
  static String _javaTrim(String text) {
    var start = 0;
    var end = text.length;
    while (start < end && text.codeUnitAt(start) <= 0x20) {
      start++;
    }
    while (end > start && text.codeUnitAt(end - 1) <= 0x20) {
      end--;
    }
    return text.substring(start, end);
  }

  // Every authority reachable from each one with rules, in one or more
  // steps; a cycle throws.
  static Map<String, Set<String>> _reachableFrom(
    Map<String, Set<String>> direct,
  ) {
    final reachable = <String, Set<String>>{};
    for (final role in direct.keys) {
      final seen = <String>{};
      final pending = [...direct[role]!];
      while (pending.isNotEmpty) {
        final next = pending.removeLast();
        if (next == role) {
          throw ArgumentError('Cycle in the role hierarchy at $role');
        }
        if (seen.add(next)) {
          pending.addAll(direct[next] ?? const {});
        }
      }
      reachable[role] = seen;
    }
    return reachable;
  }

  final Map<String, Set<String>> _reachable;

  @override
  List<GrantedAuthority> getReachableGrantedAuthorities(
    Iterable<GrantedAuthority> authorities,
  ) {
    // As Spring's: each name once (the first authority with it), and every
    // authority without a name kept as it is.
    final result = <GrantedAuthority>{};
    final names = <String>{};
    for (final authority in authorities) {
      final name = authority.authority;
      if (name == null) {
        result.add(authority);
        continue;
      }
      if (!names.add(name)) {
        continue;
      }
      result.add(authority);
      for (final implied in _reachable[name] ?? const <String>{}) {
        if (names.add(implied)) {
          result.add(SimpleGrantedAuthority(implied));
        }
      }
    }
    return result.toList();
  }
}

/// Builds a [RoleHierarchyImpl] rule by rule, adding its prefix to every
/// name: `role('ADMIN').implies(['STAFF', 'USER'])`.
///
/// Get one from [RoleHierarchyImpl.withDefaultRolePrefix] (`ROLE_`) or
/// [RoleHierarchyImpl.withRolePrefix]. The prefix is added to every name
/// as it is, as Spring does: `role('ROLE_ADMIN')` with the default prefix
/// is `ROLE_ROLE_ADMIN`. A role given twice gets the implied roles of both
/// calls. For rules with names of different kinds (`ROLE_ADMIN` and
/// `books:write`), use `withRolePrefix('')` and full names, or
/// [RoleHierarchyImpl.fromHierarchy].
///
/// ```dart
/// @Bean()
/// RoleHierarchy roleHierarchy() => RoleHierarchyImpl.withDefaultRolePrefix()
///     .role('ADMIN').implies(['STAFF', 'USER'])
///     .role('STAFF').implies(['GUEST'])
///     .build();
/// ```
///
/// Spring (Java): `RoleHierarchyImpl.Builder`.
final class RoleHierarchyBuilder {
  RoleHierarchyBuilder._(this.rolePrefix);

  /// Put before every role of the rules; may be empty.
  final String rolePrefix;

  final _hierarchy = <String, Set<String>>{};

  /// Starts the rule of [role]; say what it includes with
  /// [ImpliedRoles.implies].
  ///
  /// Throws an [ArgumentError] when [role] is empty or blank.
  ImpliedRoles role(String role) {
    if (role.trim().isEmpty) {
      throw ArgumentError('role must not be empty');
    }
    return ImpliedRoles._(this, role);
  }

  /// The hierarchy of the rules given so far.
  ///
  /// Throws an [ArgumentError] for a cycle (`ADMIN` implies `USER` and
  /// `USER` implies `ADMIN`).
  RoleHierarchyImpl build() => RoleHierarchyImpl._(_hierarchy);

  RoleHierarchyBuilder _add(String role, List<String> impliedRoles) {
    final implied = _hierarchy.putIfAbsent('$rolePrefix$role', () => {});
    for (final impliedRole in impliedRoles) {
      // Checked as an authority name: it cannot be empty.
      implied.add(SimpleGrantedAuthority('$rolePrefix$impliedRole').authority);
    }
    return this;
  }
}

/// The second half of a rule of a [RoleHierarchyBuilder]: the roles one
/// role includes.
///
/// Spring (Java): `RoleHierarchyImpl.Builder.ImpliedRoles`.
final class ImpliedRoles {
  ImpliedRoles._(this._builder, this._role);

  final RoleHierarchyBuilder _builder;
  final String _role;

  /// Says that the role includes [impliedRoles], each with the builder's
  /// prefix added, and returns the builder for the next rule.
  ///
  /// Throws an [ArgumentError] when [impliedRoles] is empty, or when a
  /// role and the prefix together are empty.
  RoleHierarchyBuilder implies(List<String> impliedRoles) {
    if (impliedRoles.isEmpty) {
      throw ArgumentError('at least one implied role must be provided');
    }
    return _builder._add(_role, impliedRoles);
  }
}

// The authority names of a role check: [prefix] before each role, which
// must not start with it already (Spring's toNamedRolesArray). [rule] and
// [instead] name the check and its authority twin in the error.
List<String> _prefixedRoles(
  List<String> roles,
  String prefix, {
  required String rule,
  required String instead,
}) => [
  for (final role in roles)
    if (prefix.isNotEmpty && role.startsWith(prefix))
      throw ArgumentError(
        '$role should not start with $prefix since $prefix is '
        'automatically prepended when using $rule. Consider using $instead '
        'instead.',
      )
    else
      '$prefix$role',
];

/// An [AuthorizationManager] that grants access when the user has one of
/// the given [authorities], after the [roleHierarchy] expanded the user's
/// own.
///
/// It is behind `hasRole`, `hasAnyRole`, `hasAuthority` and
/// `hasAnyAuthority` of the web rules, and behind `@Secured` and
/// `@RolesAllowed`. Names are compared exactly: `role_admin` is not
/// `ROLE_ADMIN`. It denies when there is no authentication or its
/// `isAuthenticated` flag is `false`. An anonymous user has that flag set,
/// so a rule for `ROLE_ANONYMOUS` grants them.
///
/// ```dart
/// // A rule built by hand, for code that composes managers.
/// final admins = AuthorityAuthorizationManager<RequestAuthorizationContext>
///     .hasRole('ADMIN');
/// ```
///
/// Spring (Java): `AuthorityAuthorizationManager.hasRole("ADMIN")`. Spring
/// 7 grants an `Authentication` whose `isAuthenticated` flag is `false`
/// when it holds the authority; here it is denied.
final class AuthorityAuthorizationManager<T>
    implements AuthorizationManager<T> {
  AuthorityAuthorizationManager._(
    List<String> authorities, {
    this.roleHierarchy = const NullRoleHierarchy(),
  }) : authorities = _checked(authorities);

  /// Grants users with the role [role]: `hasRole('ADMIN')` looks for
  /// `ROLE_ADMIN`.
  ///
  /// Throws an [ArgumentError] when [role] already starts with
  /// [rolePrefix]; use [AuthorityAuthorizationManager.hasAuthority] for
  /// full names.
  factory AuthorityAuthorizationManager.hasRole(
    String role, {
    String rolePrefix = 'ROLE_',
    RoleHierarchy roleHierarchy = const NullRoleHierarchy(),
  }) => AuthorityAuthorizationManager._(
    _prefixedRoles(
      [role],
      rolePrefix,
      rule: 'hasRole',
      instead: 'hasAuthority',
    ),
    roleHierarchy: roleHierarchy,
  );

  /// Grants users with any of [roles], each with [rolePrefix] added.
  ///
  /// Throws an [ArgumentError] when [roles] is empty, names a role twice,
  /// or has a role that already starts with [rolePrefix].
  factory AuthorityAuthorizationManager.hasAnyRole(
    List<String> roles, {
    String rolePrefix = 'ROLE_',
    RoleHierarchy roleHierarchy = const NullRoleHierarchy(),
  }) => AuthorityAuthorizationManager._(
    _prefixedRoles(
      roles,
      rolePrefix,
      rule: 'hasAnyRole',
      instead: 'hasAnyAuthority',
    ),
    roleHierarchy: roleHierarchy,
  );

  /// Grants users with [authority], used as written (no prefix added).
  factory AuthorityAuthorizationManager.hasAuthority(
    String authority, {
    RoleHierarchy roleHierarchy = const NullRoleHierarchy(),
  }) => AuthorityAuthorizationManager._([
    authority,
  ], roleHierarchy: roleHierarchy);

  /// Grants users with any of [authorities], used as written.
  ///
  /// Throws an [ArgumentError] when [authorities] is empty or names an
  /// authority twice.
  factory AuthorityAuthorizationManager.hasAnyAuthority(
    List<String> authorities, {
    RoleHierarchy roleHierarchy = const NullRoleHierarchy(),
  }) => AuthorityAuthorizationManager._(
    authorities,
    roleHierarchy: roleHierarchy,
  );

  // Spring asserts the list is not empty and keeps it in a Set.of, which
  // refuses a repeated name.
  static List<String> _checked(List<String> authorities) {
    if (authorities.isEmpty) {
      throw ArgumentError('authorities cannot be empty');
    }
    final seen = <String>{};
    for (final authority in authorities) {
      if (!seen.add(authority)) {
        throw ArgumentError('duplicate authority: $authority');
      }
    }
    return List.unmodifiable(authorities);
  }

  /// The full authority names, any one of which grants access.
  final List<String> authorities;

  /// Adds the authorities implied by the user's roles before the check.
  final RoleHierarchy roleHierarchy;

  @override
  AuthorizationResult authorize(
    Authentication? Function() authentication,
    T object,
  ) {
    final current = authentication();
    final granted =
        current != null &&
        current.isAuthenticated &&
        _has(current, authorities);
    return AuthorityAuthorizationDecision(granted, authorities);
  }

  bool _has(Authentication authentication, List<String> wanted) {
    final held = AuthorityUtils.authorityListToSet(
      roleHierarchy.getReachableGrantedAuthorities(authentication.authorities),
    );
    return wanted.any(held.contains);
  }

  @override
  String toString() =>
      'AuthorityAuthorizationManager[authorities=$authorities]';
}

/// An [AuthorizationManager] that grants access only when the user has
/// every one of the given [authorities], after the [roleHierarchy]
/// expanded the user's own.
///
/// It is behind `hasAllRoles` and `hasAllAuthorities` of the web rules and
/// of security expressions. It denies when there is no authentication or
/// its `isAuthenticated` flag is `false`. Its decision is an
/// [AuthorityAuthorizationDecision] listing the authorities the user was
/// missing.
///
/// ```dart
/// // Readers who may also export.
/// final exporters =
///     AllAuthoritiesAuthorizationManager<RequestAuthorizationContext>
///         .hasAllAuthorities(['reports:read', 'reports:export']);
/// ```
///
/// Spring (Java):
/// `AllAuthoritiesAuthorizationManager.hasAllAuthorities("reports:read",
/// "reports:export")`.
final class AllAuthoritiesAuthorizationManager<T>
    implements AuthorizationManager<T> {
  AllAuthoritiesAuthorizationManager._(
    List<String> authorities, {
    this.roleHierarchy = const NullRoleHierarchy(),
  }) : authorities = _checked(authorities);

  /// Grants users with every one of [roles], each with [rolePrefix] added:
  /// `hasAllRoles(['ADMIN', 'AUDITOR'])` needs `ROLE_ADMIN` and
  /// `ROLE_AUDITOR`.
  ///
  /// Throws an [ArgumentError] when [roles] is empty or has a role that
  /// already starts with [rolePrefix].
  ///
  /// Spring (Java): `hasAllRoles(...)`, and
  /// `hasAllPrefixedAuthorities(rolePrefix, ...)` for another prefix.
  factory AllAuthoritiesAuthorizationManager.hasAllRoles(
    List<String> roles, {
    String rolePrefix = 'ROLE_',
    RoleHierarchy roleHierarchy = const NullRoleHierarchy(),
  }) => AllAuthoritiesAuthorizationManager._(
    _prefixedRoles(
      roles,
      rolePrefix,
      rule: 'hasAllRoles',
      instead: 'hasAllAuthorities',
    ),
    roleHierarchy: roleHierarchy,
  );

  /// Grants users with every one of [authorities], used as written.
  ///
  /// Throws an [ArgumentError] when [authorities] is empty.
  factory AllAuthoritiesAuthorizationManager.hasAllAuthorities(
    List<String> authorities, {
    RoleHierarchy roleHierarchy = const NullRoleHierarchy(),
  }) => AllAuthoritiesAuthorizationManager._(
    authorities,
    roleHierarchy: roleHierarchy,
  );

  // Never empty: "all of nothing" would grant everyone.
  static List<String> _checked(List<String> authorities) {
    if (authorities.isEmpty) {
      throw ArgumentError('authorities cannot be empty');
    }
    return List.unmodifiable(authorities);
  }

  /// The full authority names, all of which are needed.
  final List<String> authorities;

  /// Adds the authorities implied by the user's roles before the check.
  final RoleHierarchy roleHierarchy;

  @override
  AuthorityAuthorizationDecision authorize(
    Authentication? Function() authentication,
    T object,
  ) {
    final current = authentication();
    final held = current == null || !current.isAuthenticated
        ? const <String>{}
        : AuthorityUtils.authorityListToSet(
            roleHierarchy.getReachableGrantedAuthorities(current.authorities),
          );
    final missing = [
      for (final authority in authorities)
        if (!held.contains(authority)) authority,
    ];
    return AuthorityAuthorizationDecision(missing.isEmpty, missing);
  }

  @override
  String toString() =>
      'AllAuthoritiesAuthorizationManager[authorities=$authorities]';
}

/// An [AuthorizationManager] that grants by the kind of login, not by
/// authorities: any real login, a full login, or only anonymous users.
///
/// It is behind the web rules `authenticated()`, `fullyAuthenticated()`
/// and `anonymous()`.
///
/// Spring (Java): `AuthenticatedAuthorizationManager`.
final class AuthenticatedAuthorizationManager<T>
    implements AuthorizationManager<T> {
  const AuthenticatedAuthorizationManager._(this._kind, this._resolver);

  /// Grants any real login; denies anonymous users and requests with no
  /// authentication.
  const AuthenticatedAuthorizationManager.authenticated({
    AuthenticationTrustResolver resolver =
        const AuthenticationTrustResolverImpl(),
  }) : this._(_Kind.authenticated, resolver);

  /// Grants a real login made in this session (not "remember me"); here
  /// the same as [AuthenticatedAuthorizationManager.authenticated].
  const AuthenticatedAuthorizationManager.fullyAuthenticated({
    AuthenticationTrustResolver resolver =
        const AuthenticationTrustResolverImpl(),
  }) : this._(_Kind.fully, resolver);

  /// Grants only anonymous users, for pages such as a login or sign-up
  /// form that logged-in users should not see.
  const AuthenticatedAuthorizationManager.anonymous({
    AuthenticationTrustResolver resolver =
        const AuthenticationTrustResolverImpl(),
  }) : this._(_Kind.anonymous, resolver);

  final _Kind _kind;
  final AuthenticationTrustResolver _resolver;

  @override
  AuthorizationResult authorize(
    Authentication? Function() authentication,
    T object,
  ) {
    final current = authentication();
    return AuthorizationDecision(switch (_kind) {
      _Kind.authenticated => _resolver.isAuthenticated(current),
      _Kind.fully => _resolver.isFullyAuthenticated(current),
      _Kind.anonymous => _resolver.isAnonymous(current),
    });
  }

  @override
  String toString() => 'AuthenticatedAuthorizationManager[${_kind.name}]';
}

enum _Kind { authenticated, fully, anonymous }

/// An [AuthorizationManager] that gives the same answer every time,
/// without looking at the user.
///
/// It is behind the web rules `permitAll()` and `denyAll()`.
///
/// Spring (Java): `SingleResultAuthorizationManager`.
final class SingleResultAuthorizationManager<T>
    implements AuthorizationManager<T> {
  /// A manager that always answers [result].
  const SingleResultAuthorizationManager(this.result);

  /// Grants everyone, logged in or not.
  const SingleResultAuthorizationManager.permitAll()
    : result = AuthorizationDecision.granted;

  /// Denies everyone, even logged-in users.
  const SingleResultAuthorizationManager.denyAll()
    : result = AuthorizationDecision.denied;

  /// The answer given every time.
  final AuthorizationResult result;

  @override
  AuthorizationResult authorize(
    Authentication? Function() authentication,
    T object,
  ) => result;

  @override
  String toString() =>
      'SingleResultAuthorizationManager[granted=${result.isGranted}]';
}

/// Builds one [AuthorizationManager] out of several: either, both, or the
/// opposite.
///
/// ```dart
/// // Admins, or the user named in the path.
/// final rule = AuthorizationManagers.anyOf<RequestAuthorizationContext>([
///   AuthorityAuthorizationManager.hasRole('ADMIN'),
///   const SameUser(),
/// ]);
/// ```
///
/// Spring (Java): `AuthorizationManagers`.
abstract final class AuthorizationManagers {
  /// A manager that asks [managers] in order and grants as soon as one
  /// grants.
  ///
  /// It denies when at least one denied and none granted, and abstains
  /// (so the caller denies) when all abstain.
  static AuthorizationManager<T> anyOf<T>(
    List<AuthorizationManager<T>> managers,
  ) => _Combined(managers, any: true);

  /// A manager that asks [managers] in order and denies as soon as one
  /// denies.
  ///
  /// Abstentions are skipped. It grants when at least one granted and none
  /// denied, and abstains (so the caller denies) when all abstain.
  static AuthorizationManager<T> allOf<T>(
    List<AuthorizationManager<T>> managers,
  ) => _Combined(managers, any: false);

  /// A manager answering the opposite of [manager]; an abstention stays an
  /// abstention, so the caller still denies.
  static AuthorizationManager<T> not<T>(AuthorizationManager<T> manager) =>
      _Not(manager);
}

final class _Combined<T> implements AuthorizationManager<T> {
  _Combined(List<AuthorizationManager<T>> managers, {required this.any})
    : managers = List.unmodifiable(managers);

  final List<AuthorizationManager<T>> managers;
  final bool any;

  @override
  Future<AuthorizationResult?> authorize(
    Authentication? Function() authentication,
    T object,
  ) async {
    var decided = false;
    for (final manager in managers) {
      final result = await manager.authorize(authentication, object);
      if (result == null) {
        continue;
      }
      decided = true;
      if (any && result.isGranted) {
        return AuthorizationDecision.granted;
      }
      if (!any && !result.isGranted) {
        return AuthorizationDecision.denied;
      }
    }
    if (!decided) {
      return null;
    }
    return any ? AuthorizationDecision.denied : AuthorizationDecision.granted;
  }
}

final class _Not<T> implements AuthorizationManager<T> {
  _Not(this.manager);

  final AuthorizationManager<T> manager;

  @override
  Future<AuthorizationResult?> authorize(
    Authentication? Function() authentication,
    T object,
  ) async {
    final result = await manager.authorize(authentication, object);
    return result == null ? null : AuthorizationDecision(!result.isGranted);
  }
}
