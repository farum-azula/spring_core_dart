// The test provider's RS256 signing key: ID tokens are verified with the
// provider's JWK Set by default, so the fake providers sign theirs.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

Uint8List _bytes(BigInt value, int length) {
  final out = Uint8List(length);
  var v = value;
  for (var i = length - 1; i >= 0; i--) {
    out[i] = (v & BigInt.from(0xff)).toInt();
    v >>= 8;
  }
  return out;
}

/// An RSA key of 2 048 bits that signs RS256 JWTs and gives its public
/// JWK.
final class TestSigningKey {
  /// A new key with the key id [kid].
  TestSigningKey(this.kid) {
    final random = Random.secure();
    final secure = FortunaRandom()
      ..seed(
        KeyParameter(
          Uint8List.fromList(List.generate(32, (_) => random.nextInt(256))),
        ),
      );
    final pair =
        (RSAKeyGenerator()..init(
              ParametersWithRandom(
                RSAKeyGeneratorParameters(BigInt.from(65537), 2048, 64),
                secure,
              ),
            ))
            .generateKeyPair();
    _public = pair.publicKey;
    _private = pair.privateKey;
  }

  /// The key id, the `kid` of the JWK and of the tokens' headers.
  final String kid;
  late final RSAPublicKey _public;
  late final RSAPrivateKey _private;

  /// The public key as a JWK.
  Map<String, Object?> get jwk => {
    'kty': 'RSA',
    'kid': kid,
    'use': 'sig',
    'alg': 'RS256',
    'n': _b64(_bytes(_public.modulus!, (_public.modulus!.bitLength + 7) ~/ 8)),
    'e': _b64(_bytes(_public.exponent!, 3)),
  };

  /// The JWK Set of this key.
  Map<String, Object?> get jwkSet => {
    'keys': [jwk],
  };

  /// [claims] as an RS256 JWT signed with this key.
  String sign(Map<String, Object?> claims) {
    final header = {'alg': 'RS256', 'kid': kid, 'typ': 'JWT'};
    final input =
        '${_b64(utf8.encode(jsonEncode(header)))}.'
        '${_b64(utf8.encode(jsonEncode(claims)))}';
    final signer = RSASigner(SHA256Digest(), '0609608648016503040201')
      ..init(true, PrivateKeyParameter<RSAPrivateKey>(_private));
    final signature = signer.generateSignature(
      Uint8List.fromList(ascii.encode(input)),
    );
    return '$input.${_b64(signature.bytes)}';
  }
}

/// The key of the fake providers, made once per test file.
final TestSigningKey providerKey = TestSigningKey('k1');
