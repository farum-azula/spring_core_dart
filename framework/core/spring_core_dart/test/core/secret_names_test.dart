// SecretNames: the one rule for names whose values are masked, shared by
// the data starter's statement logging and the generated toString() of
// @ToString.
import 'package:spring_core_dart/core.dart';
import 'package:test/test.dart';

void main() {
  group('SecretNames.looksSecret', () {
    for (final name in [
      'password',
      'passwordHash',
      'password_hash',
      'apiKey',
      'api_key',
      'apikey',
      'refreshToken',
      'refresh-token',
      'clientSecret',
      'CLIENT_SECRET',
      'pwd',
      'dbPwd',
      'credentials',
      // One word that contains a secret word.
      'sslpassword',
      'sslPassword',
      'dbpassword',
      'DBPASSWORD',
      'apitoken',
      'accesstoken',
      'clientsecret',
      'privatekey',
      'privateKey',
      'private-key',
      'private_key',
      'secretkey',
      'accesskey',
      'signingKey',
      'encryptionKey',
      'userpasswd',
      'passphrase',
      'sslkeypassword',
      'credential',
      'dbcredentials',
      'pass_word',
      'key',
      'ssh.key',
      'tokens_per_page',
      // F7: more names that hold a secret.
      'pin',
      'cardPin',
      'otp',
      'cvv',
      'passcode',
      'sessionId',
      'session_id',
      'user.jwt',
      'idJwt',
      'sentry.dsn',
      'connectionString',
      'mnemonic',
      'seedPhrase',
      'hmac',
      'Authorization',
      'Proxy-Authorization',
      'Cookie',
      'Set-Cookie',
      'bearer',
      'client_assertion',
      'code_verifier',
    ]) {
      test(
        '$name is secret',
        () => expect(SecretNames.looksSecret(name), isTrue),
      );
    }
    for (final name in [
      'monkey',
      'tokenizer',
      'tokenizerName',
      'tokenise',
      'tokenization',
      'secretary',
      'secretaryName',
      'title',
      'keyboard',
      'keyword',
      'keywords',
      'turkey',
      'donkey',
      'hockey',
      'passenger',
      'passage',
      'compass',
      'year',
      'name',
      'sslmode',
      'currentSchema',
      'application_name',
      'pw',
      // Settings of a secret thing, not its value.
      'spring.security.oauth2.resourceserver.jwt.issuer-uri',
      'server.servlet.session.timeout',
      'server.servlet.session.cookie.name',
      'authorizationServerUrl',
      'pinned',
      'spinner',
      '',
    ]) {
      test(
        '$name is not',
        () => expect(SecretNames.looksSecret(name), isFalse),
      );
    }
  });

  test('the mask is six stars', () => expect(SecretNames.masked, '******'));

  test('the signature of a signed address is masked, a field of that name '
      'is not secret', () {
    for (final name in ['sig', 'Signature', 'X-Amz-Signature']) {
      expect(SecretNames.looksSecret(name), isFalse, reason: name);
      expect(SecretNames.isSecretParameter(name), isTrue, reason: name);
      expect(
        SecretNames.maskedUrl('https://cdn.test/a.yml?sp=r&$name=s3cr3t'),
        'https://cdn.test/a.yml?sp=r&$name=******',
      );
    }
    for (final name in ['design', 'signature_version', 'page']) {
      expect(SecretNames.isSecretParameter(name), isFalse, reason: name);
    }
  });

  test('an address that does not parse is masked by the place of its '
      'secrets', () {
    for (final (value, shown) in const [
      ('https://ada:pa#ss@h/a.png', 'https://ada:******@h/a.png'),
      ('https://ada:pa/ss@h/a.png', 'https://ada:******@h/a.png'),
      ('https://ada:pa?ss@h/a.png', 'https://ada:******@h/a.png'),
      ('https://ada:p#s@s@h/a.png', 'https://ada:******@h/a.png'),
      ('https://ada:p@s#s@h/a.png', 'https://ada:******@h/a.png'),
      ('https://ada:#pass@h/a.png', 'https://ada:******@h/a.png'),
      ('https://ada:12?ss@h/a.png', 'https://ada:******@h/a.png'),
      (
        'https://ada:pa#ss@h/a.png?page=2&token=t0k',
        'https://ada:******@h/a.png?page=2&token=******',
      ),
      ('https://h:port/a?token=t0k', 'https://h:port/a?token=******'),
      (
        'optional:https://ada:pw@h/app.yml?token=t0k',
        'optional:https://ada:******@h/app.yml?token=******',
      ),
      (
        'jdbc:postgresql://ada:pw@h/shop',
        'jdbc:postgresql://ada:******@h/shop',
      ),
    ]) {
      expect(SecretNames.maskedUrl(value), shown, reason: value);
      expect(SecretNames.maskedUrlsIn('at [$value]'), 'at [$shown]');
    }
    // In a text a space or a comma would end these.
    for (final (value, shown) in const [
      ('https://ada:pa s#s@h/a.png', 'https://ada:******@h/a.png'),
      (
        'postgres://ada:pw@h1:5432,h2:5432/shop?sslpassword=s3',
        'postgres://ada:******@h1:5432,h2:5432/shop?sslpassword=******',
      ),
    ]) {
      expect(SecretNames.maskedUrl(value), shown, reason: value);
    }
    for (final value in const [
      'https://h:port/a.png',
      'https://h:8080/@scope/a.png',
      'https://h:8080/a.png#ada@h.test',
      'https://h?mail=ada@h.test',
      'optional:https://h/app.yml',
      'jdbc:sqlite::memory:',
      'resources:a.yml',
      'mail ada@h.test: hello',
    ]) {
      expect(SecretNames.maskedUrl(value), value);
      expect(SecretNames.maskedUrlsIn(value), value);
    }
  });

  test('an @ in the value of a secret parameter is no end of a password: the '
      'whole value is masked, the host and the port stay', () {
    for (final (value, shown) in const [
      (
        'redis://cache.test:6379?password=p@ssw0rd',
        'redis://cache.test:6379?password=******',
      ),
      (
        'https://ada:pw@h.test?token=abc@s3cret&page=2',
        'https://ada:******@h.test?token=******&page=2',
      ),
      ('http://h.test:8080?token=a@b', 'http://h.test:8080?token=******'),
    ]) {
      expect(SecretNames.maskedUrl(value), shown, reason: value);
      expect(SecretNames.maskedUrlsIn('at [$value]'), 'at [$shown]');
    }
    // Which `@` ends the password cannot be told: none of it is shown.
    for (final value in const [
      'https://ada:pa?token=ss@h.test/a.png',
      'https://ada:#pa?token=ss@h.test/a.png',
    ]) {
      expect(SecretNames.maskedUrl(value), 'https://ada:******');
    }
  });

  test('a parameter whose name is not percent-encoded, or badly, is judged as '
      'written', () {
    for (final (value, shown) in const [
      ('https://h.test/a?größe=1', 'https://h.test/a?größe=1'),
      ('https://h.test/a?100%=1&%zz=2', 'https://h.test/a?100%=1&%zz=2'),
      ('https://h.test/a?%FF=1', 'https://h.test/a?%FF=1'),
      ('https://h.test/a?größe_token=1', 'https://h.test/a?größe_token=******'),
      ('https://h.test/a?api%5Fkey=1', 'https://h.test/a?api%5Fkey=******'),
      ('https://h.test/a?%zz+token=1', 'https://h.test/a?%zz+token=******'),
    ]) {
      expect(SecretNames.maskedUrl(value), shown, reason: value);
      expect(SecretNames.maskedUrlsIn('at [$value]'), 'at [$shown]');
    }
  });

  test('a comma, a quote or a bracket in the password of an address in a '
      'text does not end it', () {
    expect(
      SecretNames.maskedUrlsIn(
        "postgres://ada:PA,S(S'W@db/shop, https://bob:s3@h/a.yml",
      ),
      'postgres://ada:******@db/shop, https://bob:******@h/a.yml',
    );
    expect(
      SecretNames.maskedUrlsIn('https://a.test/x,https://bob:s3@h/a.yml'),
      'https://a.test/x,https://bob:******@h/a.yml',
    );
  });
}
