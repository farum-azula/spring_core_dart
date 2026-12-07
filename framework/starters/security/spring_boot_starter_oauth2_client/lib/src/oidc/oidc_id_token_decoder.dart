import 'package:spring_boot_starter_oauth2_client/src/oidc/oidc_id_token.dart';
import 'package:spring_boot_starter_oauth2_client/src/registration/client_registration.dart';

/// Turns the raw ID token of a token response into a checked
/// [OidcIdToken]: its signature with the provider's keys, then its
/// claims.
///
/// A login, and the refresh of an authorized client
/// (`RefreshTokenOAuth2AuthorizedClientProvider`), call it with the
/// `id_token` the token endpoint returned. The starter's default,
/// `JwkSetOidcIdTokenDecoder` on the `httpTransport` bean, checks the
/// signature with the registration's JWK Set and then the issuer, the
/// audience, `azp`, the expiry and the issue time, as Spring's
/// `OidcIdTokenDecoderFactory`; the security starter replaces it on a
/// server with its own, built on the resource server's JOSE code. A
/// decoder of your own runs the same claim checks:
///
/// ```dart
/// // ID tokens of a registration signed with ES256 instead of RS256.
/// @Bean()
/// OidcIdTokenDecoder oidcIdTokenDecoder(HttpTransport transport) =>
///     JwkSetOidcIdTokenDecoder(transport, algorithms: const {'ES256'});
/// ```
///
/// Declare a bean of this type (`oidcIdTokenDecoder`) to replace the
/// default everywhere it is used.
///
/// Spring (Java): the `JwtDecoderFactory<ClientRegistration>` of
/// `OidcIdTokenDecoderFactory`, which always verifies the signature.
abstract interface class OidcIdTokenDecoder {
  /// The checked ID token of [registration] in [tokenValue].
  ///
  /// Throws an `OAuth2AuthenticationException` (`invalid_id_token`, or
  /// `missing_signature_verifier` when the registration has no way to
  /// check the signature) when the token is malformed or fails a check.
  Future<OidcIdToken> decode(
    ClientRegistration registration,
    String tokenValue,
  );
}
