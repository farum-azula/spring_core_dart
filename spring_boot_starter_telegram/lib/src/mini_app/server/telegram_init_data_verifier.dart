import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Sha256;
import 'package:spring_boot_starter_telegram/src/client/bot_token.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data.dart';
import 'package:spring_security_core/spring_security_core.dart'
    show BadCredentialsException, constantTimeEquals;

/// Checks the init data a Mini App sends its server: that Telegram signed
/// it and that it is recent, then gives it as [TelegramInitData].
///
/// It checks the `hash`, an HMAC-SHA-256 under a key made from the bot's
/// token, and rejects data whose `auth_date` is older than [maxAge], or
/// later than now by more than [clockSkew].
///
/// ```dart
/// final verifier = TelegramInitDataVerifier(BotToken(token));
/// try {
///   final data = verifier.verify(initData); // `Authorization: tma <...>`
///   print('Hello, ${data.user?.firstName}');
/// } on InvalidInitDataException catch (e) {
///   print('401: ${e.reason.name}');
/// }
/// ```
final class TelegramInitDataVerifier {
  /// A verifier of the `hash` under [token], the bot's own: for the bot's
  /// server. Data older than [maxAge] is rejected; [now] gives the time
  /// (a test's clock; [DateTime.now] when not given).
  ///
  /// It keeps only the key made from the token
  /// (`HMAC_SHA256(key: "WebAppData", message: token)`), not the token.
  TelegramInitDataVerifier(
    BotToken token, {
    this.maxAge = const Duration(hours: 1),
    DateTime Function()? now,
  }) : _secretKey = Sha256.hmac(
         utf8.encode('WebAppData'),
         utf8.encode(token.reveal()),
       ),
       _now = now ?? DateTime.now {
    if (maxAge <= Duration.zero) {
      throw ArgumentError.value(maxAge, 'maxAge', 'Must be positive');
    }
  }

  /// How far in the future an `auth_date` may be, for a server clock a
  /// little behind Telegram's: one minute.
  static const clockSkew = Duration(minutes: 1);

  /// How old an `auth_date` may be: an hour unless given.
  final Duration maxAge;

  final Uint8List _secretKey;

  final DateTime Function() _now;

  /// The init data of [raw] (the app's `Telegram.WebApp.initData`, a query
  /// string), once its hash and its `auth_date` are checked.
  ///
  /// Throws an [InvalidInitDataException] whose
  /// [InvalidInitDataException.reason] says what failed; its message
  /// never has the token, the hash or the data.
  ///
  /// ```dart
  /// final data = verifier.verify(raw);
  /// final user = data.user!;
  /// ```
  TelegramInitData verify(String raw) {
    final Map<String, String> fields;
    try {
      fields = TelegramInitData.decodeFields(raw);
    } on FormatException {
      throw InvalidInitDataException(InvalidInitDataReason.malformed);
    }
    final hash = fields['hash'];
    if (hash == null) {
      throw InvalidInitDataException(InvalidInitDataReason.missingHash);
    }
    if (!fields.containsKey('auth_date')) {
      throw InvalidInitDataException(InvalidInitDataReason.missingAuthDate);
    }
    if (!_signed(fields, hash)) {
      throw InvalidInitDataException(InvalidInitDataReason.invalidHash);
    }
    final TelegramInitData data;
    try {
      data = TelegramInitData.unverified(raw);
    } on FormatException {
      throw InvalidInitDataException(InvalidInitDataReason.malformed);
    }
    final age = _now().difference(data.authDate);
    if (age > maxAge) {
      throw InvalidInitDataException(InvalidInitDataReason.expired);
    }
    if (age < -clockSkew) {
      throw InvalidInitDataException(InvalidInitDataReason.issuedInFuture);
    }
    return data;
  }

  // Whether [hash] is the hex of HMAC_SHA256(key: the secret key,
  // message: every field but hash, sorted by key, as `key=value` lines),
  // compared in constant time.
  bool _signed(Map<String, String> fields, String hash) {
    final keys = [
      for (final key in fields.keys)
        if (key != 'hash') key,
    ]..sort();
    final data = [for (final key in keys) '$key=${fields[key]}'].join('\n');
    final expected = Sha256.hex(Sha256.hmac(_secretKey, utf8.encode(data)));
    return constantTimeEquals(expected.codeUnits, hash.codeUnits);
  }
}

/// Init data a [TelegramInitDataVerifier] rejected: a request with it is
/// not authenticated (`401` on the Mini App's endpoints).
///
/// [reason] says what failed, for logs and metrics; the message is the
/// reason's text and never has the token, the hash or the data.
///
/// ```dart
/// try {
///   verifier.verify(raw);
/// } on InvalidInitDataException catch (e) {
///   if (e.reason == InvalidInitDataReason.expired) {
///     // the app was opened over an hour ago: reopen it
///   }
/// }
/// ```
final class InvalidInitDataException extends BadCredentialsException {
  /// The rejection for [reason].
  InvalidInitDataException(this.reason) : super(reason.message);

  /// What failed.
  final InvalidInitDataReason reason;
}

/// Why a [TelegramInitDataVerifier] rejected init data.
enum InvalidInitDataReason {
  /// Not a query string of fields (a malformed escape, a repeated field),
  /// or a field that does not parse (`auth_date` not seconds, `user` not a
  /// user).
  malformed('The init data is malformed'),

  /// No `hash`.
  missingHash('The init data has no hash'),

  /// No `auth_date`.
  missingAuthDate('The init data has no auth_date'),

  /// The `hash` is not the one the bot's token gives: the data was
  /// changed, or comes from another bot.
  invalidHash("The hash of the init data is not the bot's"),

  /// The `auth_date` is older than the verifier's maximum age.
  expired('The init data is older than its maximum age'),

  /// The `auth_date` is later than now by more than the clock skew.
  issuedInFuture('The auth_date of the init data is in the future');

  InvalidInitDataReason(this.message);

  /// The reason as a sentence, for logs.
  final String message;
}
