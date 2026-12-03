// A Mini App's init data on the server: the bot's HMAC-SHA-256 check with
// data-check-strings written out by hand, freshness, the rejections'
// reasons, and the parsed fields.
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Sha256;
import 'package:spring_boot_starter_telegram/src/client/bot_token.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data_verifier.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_user.dart';
import 'package:spring_security_core/spring_security_core.dart'
    show BadCredentialsException;
import 'package:test/test.dart';

String _encode(String value) => Uri.encodeQueryComponent(value);

const _token = '123456:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw';
const _otherToken = '654321:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw';

// 2025-12-01T12:00:00Z.
const _authDate = '1764590400';
final _opened = DateTime.utc(2025, 12, 1, 12);

const _userJson =
    '{"id":42,"first_name":"Ada","last_name":"Lovelace","username":"ada",'
    '"language_code":"en","is_premium":true,"allows_write_to_pm":true}';

// HMAC_SHA256(key: HMAC_SHA256(key: "WebAppData", message: token),
// message: dataCheckString), as hex.
String _hash(String dataCheckString, {String token = _token}) {
  final secretKey = Sha256.hmac(utf8.encode('WebAppData'), utf8.encode(token));
  return Sha256.hex(Sha256.hmac(secretKey, utf8.encode(dataCheckString)));
}

// The init data of the bot's tests: the fields out of order, the user
// URL-encoded, a space as `+`.
String _signedForTheBot({String token = _token, String authDate = _authDate}) {
  final dataCheckString =
      'auth_date=$authDate\n'
      'query_id=AAHdF6IQAAAAAN0XohDhrOrc\n'
      'start_param=promo 42\n'
      'user=$_userJson';
  return 'query_id=AAHdF6IQAAAAAN0XohDhrOrc'
      '&user=${_encode(_userJson)}'
      '&start_param=promo+42'
      '&auth_date=$authDate'
      '&hash=${_hash(dataCheckString, token: token)}';
}

TelegramInitDataVerifier _bot({
  Duration maxAge = const Duration(hours: 1),
  DateTime? now,
}) => TelegramInitDataVerifier(
  BotToken(_token),
  maxAge: maxAge,
  now: () => now ?? _opened.add(const Duration(minutes: 10)),
);

Matcher _rejectedFor(InvalidInitDataReason reason) => throwsA(
  isA<InvalidInitDataException>().having((e) => e.reason, 'reason', reason),
);

void main() {
  group('TelegramInitDataVerifier, the bot', () {
    test('valid init data is given back parsed', () {
      final data = _bot().verify(_signedForTheBot());
      expect(data.user?.id, 42);
      expect(data.user?.firstName, 'Ada');
      expect(data.queryId, 'AAHdF6IQAAAAAN0XohDhrOrc');
      expect(data.startParam, 'promo 42');
      expect(data.authDate, _opened);
    });

    test('a changed or an added field', () {
      final raw = _signedForTheBot();
      expect(
        () => _bot().verify(raw.replaceFirst('promo+42', 'promo+43')),
        _rejectedFor(InvalidInitDataReason.invalidHash),
      );
      expect(
        () => _bot().verify('$raw&chat_type=group'),
        _rejectedFor(InvalidInitDataReason.invalidHash),
      );
      expect(
        () => _bot().verify(raw.replaceFirst('query_id=', 'query_idx=')),
        _rejectedFor(InvalidInitDataReason.invalidHash),
      );
    });

    test('the signature is under the hash: every field but hash', () {
      const dataCheckString =
          'auth_date=$_authDate\n'
          'signature=abc\n'
          'user=$_userJson';
      final raw =
          'user=${_encode(_userJson)}&auth_date=$_authDate&signature=abc'
          '&hash=${_hash(dataCheckString)}';
      expect(_bot().verify(raw).signature, 'abc');
      expect(
        () => _bot().verify(raw.replaceFirst('signature=abc', 'signature=abd')),
        _rejectedFor(InvalidInitDataReason.invalidHash),
      );
    });

    test("another bot's token", () {
      expect(
        () => _bot().verify(_signedForTheBot(token: _otherToken)),
        _rejectedFor(InvalidInitDataReason.invalidHash),
      );
    });

    test('expired, and the maximum age', () {
      final raw = _signedForTheBot();
      expect(
        _bot(now: _opened.add(const Duration(hours: 1))).verify(raw).authDate,
        _opened,
      );
      expect(
        () => _bot(
          now: _opened.add(const Duration(hours: 1, seconds: 1)),
        ).verify(raw),
        _rejectedFor(InvalidInitDataReason.expired),
      );
      expect(
        () => _bot(
          maxAge: const Duration(minutes: 5),
          now: _opened.add(const Duration(minutes: 6)),
        ).verify(raw),
        _rejectedFor(InvalidInitDataReason.expired),
      );
    });

    test('from the future, beyond the clock skew', () {
      final raw = _signedForTheBot();
      expect(
        _bot(now: _opened.subtract(TelegramInitDataVerifier.clockSkew))
            .verify(raw)
            .authDate,
        _opened,
      );
      expect(
        () => _bot(
          now: _opened.subtract(const Duration(minutes: 1, seconds: 1)),
        ).verify(raw),
        _rejectedFor(InvalidInitDataReason.issuedInFuture),
      );
    });

    test('a missing hash or auth_date', () {
      final raw = _signedForTheBot();
      expect(
        () => _bot().verify(raw.substring(0, raw.indexOf('&hash='))),
        _rejectedFor(InvalidInitDataReason.missingHash),
      );
      const dataCheckString = 'user=$_userJson';
      expect(
        () => _bot().verify(
          'user=${_encode(_userJson)}&hash=${_hash(dataCheckString)}',
        ),
        _rejectedFor(InvalidInitDataReason.missingAuthDate),
      );
    });

    test('malformed init data', () {
      final raw = _signedForTheBot();
      expect(
        () => _bot().verify('$raw&auth_date=$_authDate'),
        _rejectedFor(InvalidInitDataReason.malformed),
      );
      expect(
        () => _bot().verify('$raw&x=%zz'),
        _rejectedFor(InvalidInitDataReason.malformed),
      );
      const dataCheckString = 'auth_date=soon';
      expect(
        () => _bot().verify('auth_date=soon&hash=${_hash(dataCheckString)}'),
        _rejectedFor(InvalidInitDataReason.malformed),
      );
      const notAUser = 'auth_date=$_authDate\nuser={"id":"42"}';
      expect(
        () => _bot().verify(
          'auth_date=$_authDate&user=${_encode('{"id":"42"}')}'
          '&hash=${_hash(notAUser)}',
        ),
        _rejectedFor(InvalidInitDataReason.malformed),
      );
    });

    test('the rejection says nothing of the token, the hash or the data', () {
      final raw = _signedForTheBot(token: _otherToken);
      final hash = raw.substring(raw.indexOf('&hash=') + 6);
      try {
        _bot().verify(raw);
        fail('accepted');
      } on InvalidInitDataException catch (e) {
        expect(e, isA<BadCredentialsException>());
        expect(e.message, InvalidInitDataReason.invalidHash.message);
        for (final secret in [_token, 'AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw']) {
          expect('$e', isNot(contains(secret)));
        }
        expect('$e', isNot(contains(hash)));
        expect('$e', isNot(contains('promo')));
      }
    });

    test('a maximum age must be positive', () {
      expect(
        () => TelegramInitDataVerifier(BotToken(_token), maxAge: Duration.zero),
        throwsArgumentError,
      );
    });
  });

  group('TelegramInitData', () {
    const user =
        '{"id":42,"is_bot":false,"first_name":"Ada","last_name":"Lovelace",'
        '"username":"ada","language_code":"en","is_premium":true,'
        '"added_to_attachment_menu":true,"allows_write_to_pm":true,'
        r'"photo_url":"https:\/\/t.me\/i\/userpic\/320\/ada.svg"}';
    const receiver = '{"id":7,"first_name":"Grace","is_bot":true}';
    const chat =
        '{"id":-1001234567890,"type":"supergroup","title":"Readers",'
        '"username":"readers","photo_url":"https://t.me/i/readers.jpeg"}';
    final raw =
        'query_id=AAHdF6IQAAAAAN0XohDhrOrc'
        '&user=${_encode(user)}'
        '&receiver=${_encode(receiver)}'
        '&chat=${_encode(chat)}'
        '&chat_type=supergroup'
        '&chat_instance=8134722200314281151'
        '&start_param=notes%2F12'
        '&can_send_after=30'
        '&auth_date=$_authDate'
        '&hash=00ff'
        '&signature=c2lnbmVk';

    test('parses every field', () {
      final data = TelegramInitData.unverified(raw);
      expect(data.raw, raw);
      expect(data.queryId, 'AAHdF6IQAAAAAN0XohDhrOrc');
      expect(
        data.user,
        isA<TelegramUser>()
            .having((u) => u.id, 'id', 42)
            .having((u) => u.isBot, 'isBot', false)
            .having((u) => u.firstName, 'firstName', 'Ada')
            .having((u) => u.lastName, 'lastName', 'Lovelace')
            .having((u) => u.username, 'username', 'ada')
            .having((u) => u.languageCode, 'languageCode', 'en')
            .having((u) => u.isPremium, 'isPremium', true),
      );
      expect(
        data.receiver,
        isA<TelegramUser>()
            .having((u) => u.id, 'id', 7)
            .having((u) => u.isBot, 'isBot', true)
            .having((u) => u.lastName, 'lastName', isNull)
            .having((u) => u.isPremium, 'isPremium', false),
      );
      expect(
        data.chat,
        isA<MiniAppChat>()
            .having((c) => c.id, 'id', -1001234567890)
            .having((c) => c.type, 'type', 'supergroup')
            .having((c) => c.title, 'title', 'Readers')
            .having((c) => c.username, 'username', 'readers')
            .having(
              (c) => c.photoUrl,
              'photoUrl',
              'https://t.me/i/readers.jpeg',
            ),
      );
      expect(data.chatType, 'supergroup');
      expect(data.chatInstance, '8134722200314281151');
      expect(data.startParam, 'notes/12');
      expect(data.canSendAfter, const Duration(seconds: 30));
      expect(data.authDate, _opened);
      expect(data.authDate.isUtc, isTrue);
      expect(data.hash, '00ff');
      expect(data.signature, 'c2lnbmVk');
      expect(data.fields['user'], user);
      expect(data.fields.keys, [
        'query_id',
        'user',
        'receiver',
        'chat',
        'chat_type',
        'chat_instance',
        'start_param',
        'can_send_after',
        'auth_date',
        'hash',
        'signature',
      ]);
      expect(() => data.fields['hash'] = 'x', throwsUnsupportedError);
    });

    test('only auth_date is required', () {
      final data = TelegramInitData.unverified('auth_date=$_authDate');
      expect(data.user, isNull);
      expect(data.receiver, isNull);
      expect(data.chat, isNull);
      expect(data.queryId, isNull);
      expect(data.canSendAfter, isNull);
      expect(data.hash, isNull);
      expect(
        () => TelegramInitData.unverified('user=${_encode(_userJson)}'),
        throwsFormatException,
      );
    });

    test('a value that does not parse', () {
      for (final field in [
        'user=${_encode('[]')}',
        'user=${_encode('{"id":42}')}',
        'user=${_encode('{"id":42,"first_name":"Ada","is_premium":"yes"}')}',
        'user=%7B',
        'chat=${_encode('{"id":1,"type":"group"}')}',
        'can_send_after=-1',
      ]) {
        expect(
          () => TelegramInitData.unverified('auth_date=$_authDate&$field'),
          throwsFormatException,
          reason: field,
        );
      }
    });

    test('decodeFields: escapes, + as a space, order, repeated fields', () {
      expect(
        TelegramInitData.decodeFields('b=1+2&a=%2B%20%26&&c&d='),
        {'b': '1 2', 'a': '+ &', 'c': '', 'd': ''},
      );
      expect(
        TelegramInitData.decodeFields('b=1&a=2').keys,
        ['b', 'a'],
      );
      expect(
        () => TelegramInitData.decodeFields('a=1&a=1'),
        throwsFormatException,
      );
      expect(
        () => TelegramInitData.decodeFields('a=%E0%A4%A'),
        throwsFormatException,
      );
    });
  });
}
