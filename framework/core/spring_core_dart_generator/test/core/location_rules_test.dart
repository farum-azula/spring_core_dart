// What a location of the configuration has to be, whatever reads it: the
// rules the build checks share (LocationRules).
import 'package:spring_core_dart_generator/src/core/builder/location_rules.dart';
import 'package:test/test.dart';

String? _address(String location, {bool insecureAllowed = false}) =>
    LocationRules.address(
      location,
      property: 'app.logo',
      insecureAllowed: insecureAllowed,
    );

void main() {
  test('a sha256 is 64 hexadecimal digits', () {
    expect(LocationRules.sha256('aB3' * 21 + 'f'), isNull);
    for (final wrong in ['', 'abc', 'g' * 64, 'a' * 65]) {
      expect(
        LocationRules.sha256(wrong),
        contains('not a SHA-256 in hexadecimal'),
        reason: wrong,
      );
    }
  });

  test('an address is secure unless allowed', () {
    expect(_address('https://cdn.example.com/a.png'), isNull);
    expect(_address('github:owner/repo/a.png@v1'), isNull);
    expect(
      _address('http://cdn.example.com/a.png'),
      allOf(
        startsWith('the connection to http://cdn.example.com/a.png is not'),
        contains('spring.remote.allow-insecure=true'),
      ),
    );
    expect(
      _address('http://cdn.example.com/a.png', insecureAllowed: true),
      isNull,
    );
  });

  test('a malformed address is told', () {
    expect(
      _address('github:owner', insecureAllowed: true),
      contains('github: takes owner/repository/path@ref'),
    );
  });

  test('a message shows no credentials', () {
    for (final location in [
      'http://user:very-secret@cdn.example.com/a.png',
      'http://cdn.example.com/a.png?token=very-secret',
    ]) {
      final problem = _address(location);
      expect(problem, contains('cdn.example.com'));
      expect(problem, isNot(contains('very-secret')), reason: location);
    }
  });

  test('another prefix is no address', () {
    expect(_address('storage:a.png'), isNull);
    expect(_address('assets/a.png'), isNull);
  });

  test('allow-insecure is what the start converts to true, or may', () {
    for (final value in ['true', 'TRUE', ' on ', 'yes', '1']) {
      expect(LocationRules.isTrue(value), isTrue, reason: value);
      expect(LocationRules.allowsInsecure(value), isTrue, reason: value);
    }
    for (final value in ['false', 'off', 'no', '0', '']) {
      expect(LocationRules.isTrue(value), isFalse, reason: value);
      expect(LocationRules.allowsInsecure(value), isFalse, reason: value);
    }
    for (final value in [r'${ALLOW_INSECURE}', r'${ALLOW_INSECURE:false}']) {
      expect(LocationRules.isTrue(value), isFalse, reason: value);
      expect(LocationRules.allowsInsecure(value), isTrue, reason: value);
    }
  });
}
