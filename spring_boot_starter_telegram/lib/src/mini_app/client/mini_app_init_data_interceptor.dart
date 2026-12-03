import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show HttpServiceGroupBuilders, RestClientHttpServiceGroupConfigurer;
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// Gives the Mini App's calls to its server their authentication
/// (APP-13): `Authorization: tma <initData>` on a call to the origin of
/// [origin] (the page's, by default), never on a call elsewhere, so the
/// init data never leaves for another site. A `401` of that origin means
/// the init data expired (Telegram gives no way to renew it while the app
/// is open): [onExpired] runs once, showing the prompt to reopen the app.
final class MiniAppInitDataInterceptor implements ClientHttpRequestInterceptor {
  /// The interceptor of [app]'s init data, for the calls to [origin].
  MiniAppInitDataInterceptor(
    this.app, {
    Uri? origin,
    this.onExpired,
  }) : origin = _originOf(origin ?? Uri.base);

  /// The bridge, whose `initData` goes with each call.
  final TelegramWebApp app;

  /// The origin of the Mini App's server; `null` for a page that has
  /// none (not served over HTTP).
  final String? origin;

  static String? _originOf(Uri page) =>
      page.isScheme('http') || page.isScheme('https') ? page.origin : null;

  /// Runs once, at the first `401` of the server.
  final Future<void> Function()? onExpired;

  var _expired = false;

  @override
  Future<HttpResponse> intercept(
    HttpRequest request,
    List<int>? body,
    ClientHttpRequestExecution execution,
  ) async {
    final url = request.url;
    final ours =
        origin != null &&
        (url.isScheme('http') || url.isScheme('https')) &&
        url.origin == origin;
    final initData = app.initData;
    if (!ours || initData.isEmpty) {
      return await execution.execute(request, body);
    }
    request.headers.set('Authorization', 'tma $initData');
    final response = await execution.execute(request, body);
    if (response.statusCode.value == 401 && !_expired) {
      _expired = true;
      await onExpired?.call();
    }
    return response;
  }
}

/// The HTTP service groups of the Mini App (APP-13): each without a base
/// URL calls the page's origin (the bot's server), and every group's calls
/// carry the init data to that origin ([interceptor]).
final class MiniAppServiceGroups
    implements RestClientHttpServiceGroupConfigurer {
  /// The groups' setup, with [interceptor].
  const MiniAppServiceGroups(this.interceptor);

  /// Adds the init data.
  final MiniAppInitDataInterceptor interceptor;

  @override
  void configureGroups(HttpServiceGroupBuilders groups) =>
      groups.forEachClient((group, builder) {
        final origin = interceptor.origin;
        if (builder.configuredBaseUrl == null && origin != null) {
          builder.baseUrl(origin);
        }
        builder.requestInterceptor(interceptor);
      });
}
