import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data_verifier.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication_converter.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// How a request of the Mini App is authenticated (APP-2 to APP-5): its
/// init data in `Authorization: tma <initData>`, checked by the
/// [verifier] (Telegram's hash, its age), and its user given the bot's
/// authorities ([authentication]). What Spring Security's
/// `AuthenticationConverter` (the credentials of a request) and
/// `AuthenticationProvider` (their check) are, in one.
///
/// `MiniAppAuthenticationFilter` applies it: alone, or in Spring
/// Security's chain when the application has the web security starter.
final class MiniAppAuthentication {
  /// The authentication of the requests under [path], checked by
  /// [verifier] (`null` without the bot's token: every request refused).
  MiniAppAuthentication(
    this.verifier,
    this.authentication, {
    this.path = '/api',
  }) : _prefix = path.endsWith('/') ? path : '$path/';

  /// The scheme of the `Authorization` header.
  static const String scheme = 'tma';

  /// Checks the init data; `null` without the bot's token.
  final TelegramInitDataVerifier? verifier;

  /// Gives the user their authorities, as the bot does.
  final SenderAuthenticationConverter authentication;

  /// The path of the Mini App's endpoints.
  final String path;

  final String _prefix;

  /// Whether [request] is one of the Mini App's (under [path]).
  bool covers(ServerHttpRequest request) =>
      request.path == path || request.path.startsWith(_prefix);

  /// Whether [request] carries init data (`Authorization: tma …`).
  static bool carriesInitData(ServerHttpRequest request) =>
      (request.headers['Authorization'] ?? '').startsWith('$scheme ');

  /// The authentication of [request]'s init data, and the init data;
  /// throws an [InvalidInitDataException] for none, or for one that is
  /// not Telegram's for this bot or is too old.
  Future<(TelegramAuthentication, TelegramInitData)> authenticate(
    ServerHttpRequest request,
  ) async {
    final verifier = this.verifier;
    if (!carriesInitData(request)) {
      throw InvalidInitDataException(InvalidInitDataReason.missingHash);
    }
    if (verifier == null) {
      throw InvalidInitDataException(InvalidInitDataReason.invalidHash);
    }
    final header = request.headers['Authorization']!;
    final data = verifier.verify(header.substring(scheme.length + 1).trim());
    final user =
        data.user ??
        (throw InvalidInitDataException(InvalidInitDataReason.malformed));
    return (await authentication.authenticate(user), data);
  }
}
