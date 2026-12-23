import 'dart:convert';
import 'dart:math';

/// The family's one rule for names that hold a secret: what is written
/// where a value would be shown ([masked]), and which names are secret
/// ([looksSecret]).
///
/// Values go into log lines, `toString()` texts and screens. A password,
/// an API key or a token written there leaks to everyone who reads the
/// log. Whatever writes values by name asks this rule, so one name is
/// masked everywhere or nowhere: the data starter's statement logging (the
/// bound values, a database URL's query parameters), and the `toString()`
/// the generator writes for `@ToString` (decided at build time from the
/// field's name, the value never read).
///
/// ```dart
/// String show(String name, Object? value) =>
///     SecretNames.looksSecret(name) ? SecretNames.masked : '$value';
///
/// show('title', 'Dune');       // Dune
/// show('apiKey', 'sk-123');    // ******
/// show('db_password', 'x');    // ******
/// show('keyword', 'spice');    // spice
/// ```
///
/// Spring Boot (Java): the actuator's `Sanitizer`, whose default keys
/// (`password`, `secret`, `key`, `token`, `.*credentials.*`) mask the
/// values of `/env` and `/configprops` as `******`.
abstract final class SecretNames {
  /// What is written instead of a secret value.
  static const masked = '******';

  // Words of their own that mark a secret anywhere in a name: too short,
  // or too common as a part of other words, to be looked for inside a
  // longer name.
  static const _secretWords = {'pwd', 'key'};

  // Words that mark a secret as the last word of a name (`user.jwt`,
  // `sentry.dsn`, `card_cvv`), but not before another word: `jwt.issuer-uri`,
  // `session.timeout` and `cookie.name` name settings of the thing, not
  // its value.
  static const _lastSecretWords = {
    'jwt',
    'bearer',
    'authorization',
    'cookie',
    'session',
    'dsn',
    'otp',
    'pin',
    'cvv',
    'cvc',
    'hmac',
    'assertion',
    'verifier',
  };

  // What marks a secret anywhere in a name, once its case and separators are
  // gone (`sslpassword`, `dbPassword`, `client_secret`, `apiToken`). The
  // lookaheads leave out the words that only start like one.
  static final _secretParts = RegExp(
    'password|passwd|passphrase|passcode|secret(?!ar)|credential'
    '|token(?!iz|is)|apikey|privatekey|accesskey|signingkey|encryptionkey'
    '|sessionid|connectionstring|mnemonic|seedphrase|clientassertion'
    '|codeverifier',
  );

  /// Whether [name] (a field, a parameter, a property, a column or a URL's
  /// query parameter) looks like it holds a secret. Case and separators
  /// (`_`, `-`, `.`, spaces) do not matter: `password`, `sslpassword`,
  /// `dbPassword`, `refresh_token`, `apitoken`, `CLIENT_SECRET`,
  /// `privateKey` all do.
  ///
  /// It does when the name, written together in lower case, contains
  /// `password`, `passwd`, `passphrase`, `passcode`, `secret`,
  /// `credential`, `token`, `apikey`, `privatekey`, `accesskey`,
  /// `signingkey`, `encryptionkey`, `sessionid`, `connectionstring`,
  /// `mnemonic`, `seedphrase`, `clientassertion` or `codeverifier`;
  /// when one of its words (split at separators and camel-case humps) is
  /// `pwd` or `key`; or when its last word is `jwt`, `bearer`,
  /// `authorization`, `cookie`, `session`, `dsn`, `otp`, `pin`, `cvv`,
  /// `cvc`, `hmac`, `assertion` or `verifier`. Words that merely start
  /// like these are not secret: `secretary`, `tokenizer`, `tokenise`,
  /// names that only contain the letters of `key` (`keyword`, `monkey`,
  /// `keyboard`), and settings of a secret thing (`jwt.issuer-uri`,
  /// `session.timeout`).
  ///
  /// The rule errs towards masking: `tokens_per_page` is masked. A name
  /// that holds a secret in other words (`pw`) is not.
  ///
  /// Only the name is looked at, never the value: the entries of a `Map`
  /// or a `List`, the fields of a record and the parts of a URL in a value
  /// are not inspected (a `Map<String, String> headers` field shows its
  /// `Authorization` entry). Give such a value a secret name, or mark it
  /// hidden where the writer allows it.
  static bool looksSecret(String name) {
    final lower = name.toLowerCase();
    if (_secretParts.hasMatch(lower.replaceAll(RegExp('[^a-z0-9]+'), ''))) {
      return true;
    }
    final words = name
        .replaceAllMapped(
          RegExp('([a-z0-9])([A-Z])'),
          (m) => '${m[1]}_${m[2]}',
        )
        .toLowerCase()
        .split(RegExp('[^a-z0-9]+'))
        .where((word) => word.isNotEmpty)
        .toList();
    return words.any(_secretWords.contains) ||
        (words.isNotEmpty && _lastSecretWords.contains(words.last));
  }

  /// Whether the query parameter [name] of a URL holds a secret: its name
  /// looks secret ([looksSecret]), or it is the signature of a signed
  /// address (`sig`, `Signature`, `X-Amz-Signature`), which lets whoever has
  /// it read the file. A field of that name may be anything, so
  /// [looksSecret] leaves it alone.
  static bool isSecretParameter(String name) =>
      looksSecret(name) || _signature.hasMatch(name);

  static final _signature = RegExp(
    r'(^|[^a-z])sig(nature)?$',
    caseSensitive: false,
  );

  /// [value] with the credentials a URL in it carries masked: the password
  /// of its user-info (`postgres://ada:******@db/shop`) and the value of
  /// every query parameter that is secret ([isSecretParameter],
  /// `?sslpassword=******`); the rest stays as written. An address that does
  /// not parse (a `#` or `/` in its password that is not percent-encoded,
  /// several hosts) or that follows a prefix (`optional:https://`, `jdbc:`) is
  /// masked by the place of these parts, rather too much than too little. A
  /// value without `://` is returned as it is.
  ///
  /// Spring Boot (Java): the `Sanitizer`'s masking of a URI's user-info
  /// (`SanitizingFunction.sanitizeUris()`).
  static String maskedUrl(String value) {
    final text = value.trim();
    if (!text.contains('://')) {
      return value;
    }
    final url = Uri.tryParse(text);
    final parses =
        url != null &&
        url.hasScheme &&
        url.hasAuthority &&
        !_endsInItsPassword(url);
    final password = (parses ? _password : _passwordToTheEnd).firstMatch(value);
    // Found in the text as it is: masking one of the two first could hide
    // from the other what it is to mask.
    final secrets = [
      if (password != null) _valueOf(password),
      ..._secretParameters(value, parses ? _parameter : _parameterToTheSpace),
    ]..sort((a, b) => a.start.compareTo(b.start));
    final shown = StringBuffer();
    var end = 0;
    for (final secret in secrets) {
      if (secret.start >= end) {
        shown
          ..write(value.substring(end, secret.start))
          ..write(masked);
      }
      end = max(end, secret.end);
    }
    shown.write(value.substring(end));
    return '$shown';
  }

  // The place of the secret that [match] found, its group `value`, right
  // after its first one.
  static ({int start, int end}) _valueOf(RegExpMatch match) {
    final start = match.start + match[1]!.length;
    return (start: start, end: start + match.namedGroup('value')!.length);
  }

  static Iterable<({int start, int end})> _secretParameters(
    String text,
    RegExp parameter,
  ) => parameter
      .allMatches(text)
      .where((match) => isSecretParameter(_decoded(match.namedGroup('name')!)))
      .map(_valueOf);

  // `https://ada:#pw@host/` parses: the host `ada`, the rest its fragment.
  // An `@` in the value of a secret parameter is that value's.
  static bool _endsInItsPassword(Uri url) {
    if (url.path.isNotEmpty) {
      return false;
    }
    final query = '?${url.query}';
    final secrets = _secretParameters(query, _parameter);
    return url.fragment.contains('@') ||
        '@'
            .allMatches(query)
            .any(
              (at) => !secrets.any(
                (secret) => secret.start <= at.start && at.start < secret.end,
              ),
            );
  }

  // The password of a URL's user-info; of an address that does not parse, up
  // to the last `@`, which one of its own may be.
  static final _password = RegExp('(://[^/?#@:]*:)(?<value>[^/?#]*)@');
  static final _passwordToTheEnd = RegExp(
    r'(://[^\s/?#@:]*:)(?<value>.*)@',
  );

  // A query parameter of a URL; of an address that does not parse, up to a
  // space, which may end it.
  static final _parameter = RegExp(
    '([?&](?<name>[^=&#]+)=)(?<value>[^&#]*)',
  );
  static final _parameterToTheSpace = RegExp(
    r'([?&](?<name>[^\s=&#]+)=)(?<value>[^\s&#]*)',
  );

  /// [text] with every URL in it masked as [maskedUrl] masks one: for the
  /// text of an error that may name the URL it failed on, such as an
  /// `HttpException` (`Cannot read URL [https://ada:******@host/a.yml]`,
  /// `uri = https://host/a.yml?token=******`). A URL ends at a space, a
  /// quote, a bracket, a parenthesis, `<`, `>` or a comma after its
  /// user-info.
  ///
  /// ```dart
  /// SecretNames.maskedUrlsIn(
  ///   'Cannot read URL [https://ada:s3cret@host/a.yml]: HTTP 503',
  /// ); // Cannot read URL [https://ada:******@host/a.yml]: HTTP 503
  /// ```
  static String maskedUrlsIn(String text) => text.contains('://')
      ? text.replaceAllMapped(_urlInText, (match) => maskedUrl(match[0]!))
      : text;

  static final _urlInText = RegExp(
    r'''[A-Za-z][A-Za-z0-9+.-]*://(?:[^\s/?#@]*@)?[^\s\[\]()<>"',]+''',
  );

  // The name of a parameter without its percent-encoding; a `%` that
  // encodes nothing stays.
  static String _decoded(String name) => name
      .replaceAll('+', ' ')
      .replaceAllMapped(
        _encoded,
        (match) => utf8.decode([
          for (final byte in match[0]!.split('%').skip(1))
            int.parse(byte, radix: 16),
        ], allowMalformed: true),
      );

  static final _encoded = RegExp('(?:%[0-9A-Fa-f]{2})+');
}
