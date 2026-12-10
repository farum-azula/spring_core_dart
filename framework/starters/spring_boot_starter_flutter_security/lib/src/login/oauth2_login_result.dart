import 'package:spring_boot_starter_oauth2_client/spring_boot_starter_oauth2_client.dart';

/// How a login of `OAuth2LoginService.login` ended: the user is logged in
/// (an [OAuth2LoginCompleted] with their authentication), or the page
/// left for the login (an [OAuth2LoginRedirected], in a browser) and the
/// app starts again when the browser comes back, where
/// `OAuth2LoginService.restore` finds the user. A `switch` over it covers
/// both, or does not compile.
///
/// ```dart
/// switch (await loginService.login('keycloak')) {
///   case OAuth2LoginCompleted(:final authentication):
///     showMessage('Hello, ${authentication.name}');
///   case OAuth2LoginRedirected():
///     showMessage('Off to the login page');
/// }
/// ```
sealed class OAuth2LoginResult {}

/// The user is logged in: [authentication] is in the security context.
///
/// [A] is the authentication of the login service: an
/// `OAuth2AuthenticationToken` for `NativeOAuth2LoginService`.
final class OAuth2LoginCompleted<A extends Authentication>
    implements OAuth2LoginResult {
  /// The user logged in as [authentication].
  const OAuth2LoginCompleted(this.authentication);

  /// The logged-in user's authentication, also the security context's.
  final A authentication;

  @override
  bool operator ==(Object other) =>
      other is OAuth2LoginCompleted && other.authentication == authentication;

  @override
  int get hashCode => authentication.hashCode;

  @override
  String toString() => 'OAuth2LoginCompleted($authentication)';
}

/// The page left for the login (in a browser: the server's login, or the
/// provider's page in spa mode). Nobody is logged in yet: the app starts
/// again when the browser comes back, and `OAuth2LoginService.restore`
/// finds the user.
final class OAuth2LoginRedirected implements OAuth2LoginResult {
  /// The page left for the login.
  const OAuth2LoginRedirected();

  @override
  bool operator ==(Object other) => other is OAuth2LoginRedirected;

  @override
  int get hashCode => (OAuth2LoginRedirected).hashCode;

  @override
  String toString() => 'OAuth2LoginRedirected';
}
