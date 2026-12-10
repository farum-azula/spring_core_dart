// Framework metadata of the expression roots, which spring_core_dart does
// not export.
// ignore: implementation_imports
import 'package:spring_core_dart/src/expression/spel_members.dart';

/// One permission held by a logged-in user, named by a string such as
/// `ROLE_ADMIN` (a role), `SCOPE_read` (an OAuth scope) or any name the
/// application chooses.
///
/// Every access check compares these names: `hasRole('ADMIN')` looks for
/// `ROLE_ADMIN` among the user's authorities, `hasAuthority('SCOPE_read')`
/// for `SCOPE_read`. An application rarely implements this interface: it
/// gives users roles (`User.withUsername('ada').roles(['ADMIN'])`), and the
/// framework creates [SimpleGrantedAuthority]s for them.
///
/// Spring (Java): `GrantedAuthority`, the same interface.
@SpelMembers(compiled: {'authority'})
abstract interface class GrantedAuthority {
  /// The name the checks compare, such as `ROLE_ADMIN`.
  ///
  /// `null` means the authority has no name a string check can match: the
  /// built-in role and authority checks ignore it, and only a custom
  /// `AuthorizationManager` that knows the class can use it.
  String? get authority;
}

/// The usual [GrantedAuthority]: nothing but its name.
///
/// Two of them are equal when their names are equal. Build one when you
/// create an `Authentication` by hand, for example in a custom login or a
/// test; users built with `User.withUsername(...)` get theirs already.
///
/// ```dart
/// // A service account authenticated by an API key gets one fixed role.
/// final token = UsernamePasswordAuthenticationToken.authenticated(
///   'billing-job',
///   null,
///   [SimpleGrantedAuthority('ROLE_SYSTEM')],
/// );
/// ```
///
/// Spring (Java): `new SimpleGrantedAuthority("ROLE_SYSTEM")`.
final class SimpleGrantedAuthority implements GrantedAuthority {
  /// An authority named [authority].
  ///
  /// Throws an [ArgumentError] when [authority] is empty.
  SimpleGrantedAuthority(String authority) : authority = _checked(authority);

  @override
  final String authority;

  static String _checked(String authority) {
    if (authority.isEmpty) {
      throw ArgumentError('A granted authority needs a non-empty name');
    }
    return authority;
  }

  @override
  bool operator ==(Object other) =>
      other is SimpleGrantedAuthority && other.authority == authority;

  @override
  int get hashCode => authority.hashCode;

  @override
  String toString() => authority;
}

/// An authority that says how the user proved who they are, and when:
/// `FACTOR_PASSWORD` for a password, `FACTOR_BEARER` for a bearer token,
/// `FACTOR_AUTHORIZATION_CODE` for an OAuth 2.0 login.
///
/// The logins add one to the authorities of the user they authenticate:
/// the password login (`DaoAuthenticationProvider`) `FACTOR_PASSWORD`,
/// the resource server's `JwtAuthenticationConverter` `FACTOR_BEARER`,
/// and `oauth2Login()` (and the Flutter starter's OAuth 2.0 logins)
/// `FACTOR_AUTHORIZATION_CODE`. A rule can then ask for the way of
/// logging in as for any authority, for example to let only a password
/// login change the password:
///
/// ```dart
/// http.authorizeHttpRequests((auth) => auth
///     .requestMatchers('/account/password').hasAuthority('FACTOR_PASSWORD')
///     .anyRequest().authenticated());
/// ```
///
/// ```dart
/// @PreAuthorize("hasAuthority('FACTOR_PASSWORD')")
/// Future<void> changePassword(String password) async { ... }
/// ```
///
/// Two are equal when they have the same name and [issuedAt]. A login of
/// your own adds one with [FactorGrantedAuthority.fromAuthority] (or
/// [FactorGrantedAuthority.fromFactor], which adds `FACTOR_`).
///
/// Spring (Java): `FactorGrantedAuthority` (Spring Security 7.0), with the
/// same constants, builder and `toString`.
final class FactorGrantedAuthority implements GrantedAuthority {
  FactorGrantedAuthority._(this.authority, this.issuedAt);

  /// A builder of the authority named [authority], such as
  /// `FACTOR_PASSWORD`.
  ///
  /// Throws an [ArgumentError] when [authority] is empty.
  static FactorGrantedAuthorityBuilder withAuthority(String authority) {
    if (authority.isEmpty) {
      throw ArgumentError(
        'A granted authority textual representation is required',
      );
    }
    return FactorGrantedAuthorityBuilder._(authority);
  }

  /// A builder of the authority of [factor], which gets the `FACTOR_`
  /// prefix: `withFactor('PASSWORD')` builds `FACTOR_PASSWORD`.
  ///
  /// Throws an [ArgumentError] when [factor] is empty or already starts
  /// with `FACTOR_`.
  static FactorGrantedAuthorityBuilder withFactor(String factor) {
    if (factor.trim().isEmpty) {
      throw ArgumentError('factor cannot be empty');
    }
    if (factor.startsWith(_prefix)) {
      throw ArgumentError("factor cannot start with '$_prefix' got '$factor'");
    }
    return withAuthority('$_prefix$factor');
  }

  /// The authority named [authority], issued now.
  static FactorGrantedAuthority fromAuthority(String authority) =>
      withAuthority(authority).build();

  /// The authority of [factor] (with the `FACTOR_` prefix), issued now.
  static FactorGrantedAuthority fromFactor(String factor) =>
      withFactor(factor).build();

  static const _prefix = 'FACTOR_';

  /// The authority of a login with an OAuth 2.0 authorization code.
  static const authorizationCodeAuthority = 'FACTOR_AUTHORIZATION_CODE';

  /// The authority of a login with a bearer token.
  static const bearerAuthority = 'FACTOR_BEARER';

  /// The authority of a login through CAS.
  static const casAuthority = 'FACTOR_CAS';

  /// The authority of a login with a one-time token.
  static const ottAuthority = 'FACTOR_OTT';

  /// The authority of a login with a password.
  static const passwordAuthority = 'FACTOR_PASSWORD';

  /// The authority of a login with a SAML response.
  static const samlResponseAuthority = 'FACTOR_SAML_RESPONSE';

  /// The authority of a login with WebAuthn (a passkey).
  static const webauthnAuthority = 'FACTOR_WEBAUTHN';

  /// The authority of a login with an X.509 client certificate.
  static const x509Authority = 'FACTOR_X509';

  @override
  final String authority;

  /// When the factor was proved (UTC). It says nothing about how long the
  /// proof stays valid; a rule that wants a recent one compares it with
  /// the clock.
  final DateTime issuedAt;

  @override
  bool operator ==(Object other) =>
      other is FactorGrantedAuthority &&
      other.authority == authority &&
      other.issuedAt == issuedAt;

  @override
  int get hashCode => Object.hash(authority, issuedAt);

  @override
  String toString() =>
      'FactorGrantedAuthority [authority=$authority, '
      'issuedAt=${issuedAt.toIso8601String()}]';
}

/// Builds a [FactorGrantedAuthority]: get one from
/// [FactorGrantedAuthority.withAuthority] or
/// [FactorGrantedAuthority.withFactor].
///
/// ```dart
/// // The factor as the token's issuer saw it.
/// final factor = FactorGrantedAuthority.withAuthority('FACTOR_BEARER')
///     .issuedAt(jwt.issuedAt!)
///     .build();
/// ```
///
/// Spring (Java): `FactorGrantedAuthority.Builder`.
final class FactorGrantedAuthorityBuilder {
  FactorGrantedAuthorityBuilder._(this._authority);

  final String _authority;
  DateTime? _issuedAt;

  /// Sets when the factor was proved.
  FactorGrantedAuthorityBuilder issuedAt(DateTime issuedAt) {
    _issuedAt = issuedAt.toUtc();
    return this;
  }

  /// The authority, issued at the time set by [issuedAt], else now.
  FactorGrantedAuthority build() => FactorGrantedAuthority._(
    _authority,
    _issuedAt ?? DateTime.now().toUtc(),
  );
}

/// Helpers that turn authority names into [GrantedAuthority] lists and
/// back.
///
/// Useful when authorities come as plain strings, for example from a
/// database column or a configuration property.
///
/// ```dart
/// // The roles column holds 'ROLE_USER, ROLE_BILLING'.
/// final authorities =
///     AuthorityUtils.commaSeparatedStringToAuthorityList(row.roles);
/// ```
///
/// Spring (Java): `AuthorityUtils`, with the same method names.
abstract final class AuthorityUtils {
  /// An empty, constant list of authorities.
  static const List<GrantedAuthority> noAuthorities = [];

  /// One [SimpleGrantedAuthority] per name in [authorities], in order.
  ///
  /// The names are used as they are (no `ROLE_` prefix is added). Throws an
  /// [ArgumentError] for an empty name.
  ///
  /// ```dart
  /// AuthorityUtils.createAuthorityList(['ROLE_USER', 'SCOPE_read']);
  /// ```
  static List<GrantedAuthority> createAuthorityList(
    Iterable<String> authorities,
  ) => [for (final name in authorities) SimpleGrantedAuthority(name)];

  /// One [SimpleGrantedAuthority] per name in a comma-separated string such
  /// as `'ROLE_A, ROLE_B'`.
  ///
  /// Spaces around each name are trimmed and empty entries are skipped, so
  /// `''` gives an empty list.
  static List<GrantedAuthority> commaSeparatedStringToAuthorityList(
    String authorities,
  ) => createAuthorityList([
    for (final name in authorities.split(','))
      if (name.trim().isNotEmpty) name.trim(),
  ]);

  /// The names of [authorities], as a set.
  ///
  /// Authorities whose name is `null` are left out.
  static Set<String> authorityListToSet(
    Iterable<GrantedAuthority> authorities,
  ) => {for (final authority in authorities) ?authority.authority};
}

/// Turns the authorities a login produced into the ones the application
/// checks.
///
/// A login through another system brings that system's names: an OAuth 2.0
/// login gives `OIDC_USER` and `SCOPE_profile`, a Keycloak token may carry
/// the realm roles `admin` and `user`. A mapper renames, adds or drops
/// them, so `@PreAuthorize("hasRole('ADMIN')")` works whatever the
/// provider called it. Declare one as a bean; the OAuth2 login applies it
/// to every user it logs in. Most applications need none: the default,
/// [NullAuthoritiesMapper], keeps the authorities as they are.
///
/// ```dart
/// // Users of the provider's group "admins" are ROLE_ADMIN here.
/// final class AdminMapper implements GrantedAuthoritiesMapper {
///   @override
///   List<GrantedAuthority> mapAuthorities(
///     Iterable<GrantedAuthority> authorities,
///   ) => [
///     ...authorities,
///     if (authorities.any((a) => a.authority == 'GROUP_admins'))
///       SimpleGrantedAuthority('ROLE_ADMIN'),
///   ];
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// @Bean
/// GrantedAuthoritiesMapper adminMapper() {
///   return authorities -> { ... };
/// }
/// ```
abstract interface class GrantedAuthoritiesMapper {
  /// The authorities to keep for [authorities]; may be empty.
  List<GrantedAuthority> mapAuthorities(Iterable<GrantedAuthority> authorities);
}

/// The [GrantedAuthoritiesMapper] that changes nothing: the default.
///
/// Spring (Java): `NullAuthoritiesMapper`.
final class NullAuthoritiesMapper implements GrantedAuthoritiesMapper {
  /// The mapper; it has no state.
  const NullAuthoritiesMapper();

  @override
  List<GrantedAuthority> mapAuthorities(
    Iterable<GrantedAuthority> authorities,
  ) => List.of(authorities);
}
