import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_oauth2_client/src/core/crypto_primitives.dart';
import 'package:spring_boot_starter_oauth2_client/src/core/log_support.dart';
import 'package:spring_boot_starter_oauth2_client/src/core/oauth2_error.dart';
import 'package:spring_boot_starter_oauth2_client/src/core/since.dart';
import 'package:spring_boot_starter_oauth2_client/src/core/token_validator.dart';
import 'package:spring_boot_starter_oauth2_client/src/oidc/oidc_id_token.dart';
import 'package:spring_boot_starter_oauth2_client/src/oidc/oidc_id_token_decoder.dart';
import 'package:spring_boot_starter_oauth2_client/src/oidc/oidc_id_token_validator.dart';
import 'package:spring_boot_starter_oauth2_client/src/registration/client_registration.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

const _log = SpringLog('spring.security.oauth2.client.oidc');

/// The starter's [OidcIdTokenDecoder]: it verifies the ID token's
/// signature with the provider's public keys (its JWK Set), then checks
/// its claims, as Spring's `OidcIdTokenDecoderFactory` does for every ID
/// token.
///
/// The starter declares one on the `httpTransport` bean as the
/// `oidcIdTokenDecoder` bean, which the logins and the refreshes of
/// authorized clients use; Sign in with Apple's sheet, whose identity
/// token comes from the operating system and not from a TLS connection
/// the app opened, is checked the same way. The signature must verify
/// with a key of the registration's `jwk-set-uri` (discovered from its
/// `issuer-uri`; fetched over HTTPS, cached, fetched once more for an
/// unknown `kid`, at most once a minute), with an algorithm of
/// [algorithms] (RS256 by default, as in Spring; ES256 can be added). The
/// JWK Set's host must be on the transport's allow list: the hosts the
/// provider properties name are (`OAuth2ProviderAllowedAddresses`), and so
/// is the `jwks_uri` of a discovered provider. A registration without a
/// `jwk-set-uri` fails with `missing_signature_verifier`, as in Spring.
/// `alg: none`, HS*, keys sent inside the token (`jwk`,
/// `jku`, `x5u`, `x5c`), `crit` headers, RSA keys under 2 048 bits or
/// with an exponent of 1 (or even, or over 64 bits) and EC points off
/// their curve are refused. The `typ` header must be `JWT` (in any case)
/// or missing (or blank), as Spring Security 7.1's
/// `JwtTypeValidator.jwt()` checks ID tokens on a server: a logout token
/// (`logout+jwt`), an access token (`at+jwt`) or a security event token
/// (`secevent+jwt`) signed by the same keys is not an ID token. Then the
/// validator of `validatorFactory` ([OidcIdTokenValidator] by default)
/// checks the issuer, the audience, `azp`, the expiry and the issue time.
/// The `nonce` is checked by the login, against the one its authorization
/// request kept ([OidcIdTokenValidator.validateNonce]), as Spring's
/// `OidcAuthorizationCodeAuthenticationProvider` does.
///
/// Servers keep the security starter's `OidcIdTokenDecoderFactory`, which
/// does the same with the full JOSE code of the resource server.
///
/// ```dart
/// final decoder = JwkSetOidcIdTokenDecoder(transport);
/// final idToken = await decoder.decode(appleRegistration, identityToken);
/// ```
///
/// Spring (Java): `OidcIdTokenDecoderFactory` (a `NimbusJwtDecoder` on
/// the registration's JWK Set URI per registration, RS256 by default,
/// `JwtValidators.createDefaultWithValidators(OidcIdTokenValidator)`), of
/// which this is the part a client needs; no HS* (the client secret as a
/// key).
final class JwkSetOidcIdTokenDecoder implements OidcIdTokenDecoder {
  /// A decoder fetching the keys through [transport] (with a
  /// `RestClient`, redirects not followed), accepting [algorithms]
  /// (`RS256` and `ES256` are known). With a `null` [transport], each JWK
  /// Set URL gets a `RestClient` of its own that calls only that URL's
  /// host on its port. `validatorFactory` makes the claim checks of a
  /// registration ([OidcIdTokenValidator] with [clockSkew] and [clock] by
  /// default).
  ///
  /// Throws an [ArgumentError] for an empty or unknown algorithm.
  JwkSetOidcIdTokenDecoder(
    this.transport, {
    Set<String> algorithms = const {'RS256'},
    this.clockSkew = const Duration(seconds: 60),
    DateTime Function()? clock,
    this._validatorFactory,
  }) : algorithms = Set.unmodifiable(algorithms),
       _clock = clock ?? DateTime.now,
       _rest = transport == null
           ? null
           : RestClient.builder()
                 .transport(transport)
                 .followRedirects(false)
                 .build() {
    if (algorithms.isEmpty ||
        algorithms.any((a) => a != 'RS256' && a != 'ES256')) {
      throw ArgumentError.value(
        algorithms,
        'algorithms',
        'must be RS256 and/or ES256',
      );
    }
  }

  /// The transport of the JWK Set requests; `null` for one per JWK Set
  /// host.
  final HttpTransport? transport;

  final RestClient? _rest;
  final Map<String, RestClient> _restByOrigin = {};
  final OAuth2TokenValidator<OidcIdToken> Function(ClientRegistration)?
  _validatorFactory;

  /// The signature algorithms accepted.
  final Set<String> algorithms;

  /// The tolerance of the time checks.
  final Duration clockSkew;

  final DateTime Function() _clock;
  final Map<String, _KeySet> _keys = {};

  /// The error code of a registration without a JWK Set URI, as Spring's
  /// `OidcIdTokenDecoderFactory`.
  static const missingSignatureVerifierErrorCode = 'missing_signature_verifier';

  static const int _maxJwkSetBytes = 512 * 1024;
  static const _refetchInterval = Duration(minutes: 1);
  static const Set<String> _embeddedKeyHeaders = {
    'jwk',
    'jku',
    'x5u',
    'x5c',
    'crit',
  };

  @override
  Future<OidcIdToken> decode(
    ClientRegistration registration,
    String tokenValue,
  ) async {
    Never fail(String description) => throw OAuth2AuthenticationException(
      OAuth2Error(OAuth2ErrorCodes.invalidIdToken, description),
    );
    final jwkSetUri = registration.providerDetails.jwkSetUri;
    if (jwkSetUri == null || jwkSetUri.isEmpty) {
      final error = OAuth2Error(
        missingSignatureVerifierErrorCode,
        'Failed to find a Signature Verifier for Client Registration: '
        "'${registration.registrationId}'. Check to ensure you have "
        'configured the JwkSet URI.',
      );
      throw OAuth2AuthenticationException(error, error.toString());
    }
    final OidcIdToken idToken;
    try {
      idToken = OidcIdToken.parse(tokenValue);
    } on FormatException catch (e) {
      fail(
        'An error occurred while attempting to decode the Jwt: ${e.message}',
      );
    }
    final parts = tokenValue.split('.');
    final header = _json(parts[0]) ?? fail('Malformed JWS header');
    final alg = header['alg'];
    if (alg is! String || !algorithms.contains(alg)) {
      fail('The JWS algorithm is not accepted');
    }
    if (header.keys.any(_embeddedKeyHeaders.contains)) {
      fail('Keys or critical extensions inside the token are not accepted');
    }
    final kid = header['kid'];
    if (kid != null && kid is! String) {
      fail('Malformed kid');
    }
    final Uint8List signature;
    try {
      signature = base64Url.decode(base64Url.normalize(parts[2]));
    } on FormatException {
      fail('Malformed JWS signature');
    }
    final input = Uint8List.fromList(ascii.encode('${parts[0]}.${parts[1]}'));
    var candidates = await _candidates(jwkSetUri, alg, kid as String?, false);
    if (candidates.isEmpty && kid != null) {
      // A key not seen yet: the provider may have rotated its keys.
      candidates = await _candidates(jwkSetUri, alg, kid, true);
    }
    if (candidates.isEmpty) {
      fail('No key of the JWK Set matches the token');
    }
    if (!candidates.any((key) => key.verify(alg, input, signature))) {
      fail('Signed JWT rejected: Invalid signature');
    }
    // After the signature, as the server's JwtTypeValidator.jwt() runs
    // (this package cannot use it: the security starter depends on it).
    final typ = header['typ'];
    if (!(typ == null ||
        (typ is String &&
            (typ.trim().isEmpty || typ.toLowerCase() == 'jwt')))) {
      fail(
        'An error occurred while attempting to decode the Jwt: the given '
        'typ value needs to be one of [JWT]',
      );
    }
    final validator =
        _validatorFactory?.call(registration) ??
        OidcIdTokenValidator(registration, clockSkew: clockSkew, clock: _clock);
    final result = validator.validate(idToken);
    if (result.hasErrors) {
      throw OAuth2AuthenticationException(result.errors.first);
    }
    return idToken;
  }

  Future<List<_Key>> _candidates(
    String jwkSetUri,
    String alg,
    String? kid,
    bool refetch,
  ) async {
    final now = _clock();
    var set = _keys[jwkSetUri];
    // At most once a minute, on a monotonic stopwatch: a wall clock set
    // back must not hold the keys of a rotation off for as long.
    if (set == null || (refetch && set.fetched.passed(_refetchInterval, now))) {
      set = _KeySet(await _fetch(jwkSetUri), Since(now));
      _keys[jwkSetUri] = set;
    }
    return [
      for (final key in set.keys)
        if (key.accepts(alg) && (kid == null || key.kid == kid)) key,
    ];
  }

  Future<List<_Key>> _fetch(String jwkSetUri) async {
    Never fail(String description) => throw OAuth2AuthenticationException(
      OAuth2Error(OAuth2ErrorCodes.invalidIdToken, description),
    );
    final HttpResponse response;
    try {
      response = await _restFor(Uri.parse(jwkSetUri))
          .get()
          .uri(Uri.parse(jwkSetUri))
          .accept('application/json, application/jwk-set+json')
          .exchange((_, answer) => answer.response);
    } on RestClientException catch (e) {
      fail('The JWK Set could not be fetched: ${e.message}');
    }
    _log.debug(
      () =>
          'The JWK Set endpoint ${logEndpoint(Uri.parse(jwkSetUri))} '
          'answered ${response.statusCode}',
    );
    if (response.statusCode != 200 ||
        response.bodyBytes.length > _maxJwkSetBytes) {
      fail('The JWK Set could not be fetched (${response.statusCode})');
    }
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      fail('The JWK Set is not JSON');
    }
    if (json is! Map<String, Object?> || json['keys'] is! List<Object?>) {
      fail('The JWK Set has no keys');
    }
    final keys = [
      for (final jwk in json['keys']! as List<Object?>)
        if (jwk is Map<String, Object?>) ?_Key.of(jwk),
    ];
    _log.debug(
      () =>
          'Loaded ${keys.length} verification keys from '
          '${logEndpoint(Uri.parse(jwkSetUri))}',
    );
    return keys;
  }

  // The application's transport, else a client of its own for the host of
  // [uri] on its port.
  RestClient _restFor(Uri uri) {
    if (_rest case final rest?) {
      return rest;
    }
    final origin = '${Uri(scheme: uri.scheme, host: uri.host, port: uri.port)}';
    return _restByOrigin[origin] ??= RestClient.builder()
        .baseUrl(origin)
        .followRedirects(false)
        .build();
  }

  static Map<String, Object?>? _json(String part) {
    try {
      final value = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(part))),
      );
      return value is Map<String, Object?> ? value : null;
    } on FormatException {
      return null;
    }
  }
}

final class _KeySet {
  _KeySet(this.keys, this.fetched);

  final List<_Key> keys;
  final Since fetched;
}

// A public signing key of the JWK Set: RSA (2 048 bits or more, an odd
// exponent above 1 of at most 64 bits) or EC on P-256. Anything else is
// left out.
final class _Key {
  _Key._(this.kid, this.alg, {this.n, this.e, this.x, this.y});

  static _Key? of(Map<String, Object?> jwk) {
    final kid = jwk['kid'];
    final alg = jwk['alg'];
    final use = jwk['use'];
    if ((kid != null && kid is! String) ||
        (alg != null && alg is! String) ||
        (use != null && use != 'sig')) {
      return null;
    }
    BigInt? number(String name) {
      final value = jwk[name];
      if (value is! String || value.isEmpty) {
        return null;
      }
      try {
        return unsignedBigInt(base64Url.decode(base64Url.normalize(value)));
      } on FormatException {
        return null;
      }
    }

    switch (jwk['kty']) {
      case 'RSA':
        final n = number('n');
        final e = number('e');
        // An exponent of 1 makes every "signature" its own message: never
        // a key. Odd and at most 64 bits, as the security starter's DPoP
        // keys (65537 in practice).
        if (n == null ||
            e == null ||
            n.bitLength < 2048 ||
            e <= BigInt.one ||
            e.isEven ||
            e.bitLength > 64) {
          return null;
        }
        return _Key._(kid as String?, alg as String?, n: n, e: e);
      case 'EC':
        final x = number('x');
        final y = number('y');
        if (jwk['crv'] != 'P-256' ||
            x == null ||
            y == null ||
            !p256IsOnCurve(x, y)) {
          return null;
        }
        return _Key._(kid as String?, alg as String?, x: x, y: y);
      default:
        return null;
    }
  }

  final String? kid;
  final String? alg;
  final BigInt? n;
  final BigInt? e;
  final BigInt? x;
  final BigInt? y;

  bool accepts(String algorithm) =>
      (alg == null || alg == algorithm) &&
      (algorithm == 'RS256' ? n != null : x != null);

  bool verify(String algorithm, Uint8List input, Uint8List signature) {
    if (algorithm == 'RS256') {
      return rsaPkcs1Sha256Verify(n!, e!, input, signature);
    }
    if (signature.length != 64) {
      return false; // JOSE wants raw R || S, never DER
    }
    return p256Verify(
      x!,
      y!,
      input,
      unsignedBigInt(signature.sublist(0, 32)),
      unsignedBigInt(signature.sublist(32)),
    );
  }
}
