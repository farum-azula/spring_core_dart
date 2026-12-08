import 'dart:async';

import 'package:spring_boot_starter_telegram/src/mini_app/server/mini_app_authentication.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data_verifier.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_scope.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

const _log = SpringLog('spring.telegram.mini-app');

/// Applies the Mini App's [authentication] to the requests under its
/// path: a valid request runs with the user's `TelegramAuthentication`,
/// in a `telegramUpdate` scope of its own, its [TelegramInitData] the
/// request's attribute [attribute] (and a controller's argument); one
/// with init data that are not valid is answered `401`.
///
/// Alone (the application has no web security starter) it is a filter of
/// the server, and a request of the Mini App without init data is `401`
/// too ([refuseWithout]). In Spring Security's chain (the generator adds
/// it there, through a `Customizer<HttpSecurity>`) a request without init
/// data goes on, for the chain's other logins and its rules to decide.
///
/// ```http
/// GET /api/notes
/// Authorization: tma query_id=...&user=...&auth_date=...&hash=...
/// ```
final class MiniAppAuthenticationFilter extends OncePerRequestFilter
    implements Ordered {
  /// The filter of [authentication]; [refuseWithout]: a request of the
  /// Mini App without init data is `401`.
  MiniAppAuthenticationFilter(this.authentication, {this.refuseWithout = true});

  /// The request attribute of the request's [TelegramInitData].
  static const String attribute = 'telegramInitData';

  /// How a request is authenticated.
  final MiniAppAuthentication authentication;

  /// Whether a request of the Mini App without init data is `401`.
  final bool refuseWithout;

  /// Early: before the application's filters, so they see the user.
  @override
  int get order => Ordered.highestPrecedence + 100;

  @override
  bool shouldNotFilter(ServerHttpRequest request) =>
      !authentication.covers(request) ||
      (!refuseWithout && !MiniAppAuthentication.carriesInitData(request));

  @override
  Future<void> doFilterInternal(
    ServerHttpRequest request,
    ServerHttpResponse response,
    WebFilterChain chain,
  ) async {
    final TelegramAuthentication user;
    final TelegramInitData data;
    try {
      (user, data) = await authentication.authenticate(request);
    } on InvalidInitDataException catch (error) {
      _log.debug(() => 'A Mini App request was refused: ${error.reason.name}');
      response.headers.set('WWW-Authenticate', MiniAppAuthentication.scheme);
      return await response.send(401, '');
    }
    request.attributes[attribute] = data;
    await TelegramScopes.run(
      () => SecurityContextHolder.runWithContext(
        () => chain.doFilter(request, response),
        SecurityContextImpl()..authentication = user,
      ),
    );
  }
}
