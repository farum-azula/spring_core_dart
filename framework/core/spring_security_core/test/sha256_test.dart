// SHA-256 against the vectors of FIPS 180-4 (the NIST examples), its HMAC
// against RFC 4231, and the PKCE code challenge against RFC 7636,
// appendix B.
import 'dart:convert';

import 'package:spring_security_core/spring_security_core.dart';
import 'package:test/test.dart';

String _hex(List<int> bytes) =>
    [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();

void main() {
  group('sha256Digest', () {
    test('the empty message', () {
      expect(
        _hex(sha256Digest(const [])),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
    });

    test('one block: "abc"', () {
      expect(
        _hex(sha256Digest(utf8.encode('abc'))),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('two blocks', () {
      expect(
        _hex(
          sha256Digest(
            utf8.encode(
              'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq',
            ),
          ),
        ),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
    });

    test('a million times "a"', () {
      expect(
        _hex(sha256Digest(List.filled(1000000, 0x61))),
        'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0',
      );
    });

    test('32 bytes, and the argument is not changed', () {
      final bytes = [1, 2, 3];
      expect(sha256Digest(bytes), hasLength(32));
      expect(bytes, [1, 2, 3]);
    });
  });

  group('hmacSha256', () {
    // RFC 4231, section 4.
    test('test case 1: a 20-byte key', () {
      expect(
        _hex(hmacSha256(List.filled(20, 0x0b), utf8.encode('Hi There'))),
        'b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7',
      );
    });

    test('test case 2: a key shorter than the output', () {
      expect(
        _hex(
          hmacSha256(
            utf8.encode('Jefe'),
            utf8.encode('what do ya want for nothing?'),
          ),
        ),
        '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843',
      );
    });

    test('test case 6: a key longer than a block is hashed first', () {
      expect(
        _hex(
          hmacSha256(
            List.filled(131, 0xaa),
            utf8.encode(
              'Test Using Larger Than Block-Size Key - Hash Key First',
            ),
          ),
        ),
        '60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54',
      );
    });

    test('32 bytes, and the arguments are not changed', () {
      final key = [1, 2, 3];
      final message = [4, 5];
      expect(hmacSha256(key, message), hasLength(32));
      expect(key, [1, 2, 3]);
      expect(message, [4, 5]);
    });
  });

  group('pkceS256Challenge', () {
    test('the vector of RFC 7636, appendix B', () {
      expect(
        pkceS256Challenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
      );
    });

    test('base64url without padding', () {
      final challenge = pkceS256Challenge('a' * 43);
      expect(challenge, hasLength(43));
      expect(challenge, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
    });
  });
}
