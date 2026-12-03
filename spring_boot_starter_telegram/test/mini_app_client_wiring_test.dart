// The Mini App's client wiring (APP-9, APP-13): the init data goes with
// the calls to the page's origin only, a 401 there prompts once to reopen
// the app, the HTTP service groups without a base URL call the page's
// origin, and the start policy is applied when its bean is made.
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_client_configuration.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:test/test.dart';

final class _Server implements ClientHttpRequestExecution {
  _Server([this.status = 200]);

  final int status;
  final seen = <HttpRequest>[];

  @override
  Future<HttpResponse> execute(HttpRequest request, List<int>? body) async {
    seen.add(request);
    return HttpResponse(status, request: request);
  }
}

HttpRequest _get(String url) =>
    HttpRequest(method: HttpMethod.get, url: Uri.parse(url));

void main() {
  final origin = Uri.parse('https://notes.example.com/app/');

  test('the init data to the page origin only', () async {
    final app = FakeTelegramWebApp(initData: 'query_id=1&hash=x');
    final interceptor = MiniAppInitDataInterceptor(app, origin: origin);
    final server = _Server();
    await interceptor.intercept(
      _get('https://notes.example.com/api/notes'),
      null,
      server,
    );
    await interceptor.intercept(
      _get('https://tracker.example.org/collect'),
      null,
      server,
    );
    expect(
      server.seen.first.headers['Authorization'],
      'tma query_id=1&hash=x',
    );
    expect(server.seen.last.headers['Authorization'], isNull);
  });

  test('no init data (outside Telegram): nothing sent', () async {
    final interceptor = MiniAppInitDataInterceptor(
      FakeTelegramWebApp(),
      origin: origin,
    );
    final server = _Server();
    await interceptor.intercept(
      _get('https://notes.example.com/api/notes'),
      null,
      server,
    );
    expect(server.seen.single.headers['Authorization'], isNull);
  });

  test('a 401 of the server prompts once to reopen the app', () async {
    var prompts = 0;
    final interceptor = MiniAppInitDataInterceptor(
      FakeTelegramWebApp(initData: 'query_id=1&hash=x'),
      origin: origin,
      onExpired: () async => prompts++,
    );
    final server = _Server(401);
    for (var i = 0; i < 2; i++) {
      await interceptor.intercept(
        _get('https://notes.example.com/api/notes'),
        null,
        server,
      );
    }
    expect(prompts, 1);
  });

  test("groups without a base URL call the page's origin", () {
    final app = FakeTelegramWebApp(initData: 'query_id=1&hash=x');
    final notes = RestClientBuilder();
    final other = RestClientBuilder().baseUrl('https://api.example.com');
    MiniAppServiceGroups(
      MiniAppInitDataInterceptor(app, origin: origin),
    ).configureGroups(
      HttpServiceGroupBuilders({
        const HttpServiceGroup('notes'): notes,
        const HttpServiceGroup('other'): other,
      }),
    );
    expect(notes.configuredBaseUrl, 'https://notes.example.com');
    expect(other.configuredBaseUrl, 'https://api.example.com');
    final local = RestClientBuilder();
    MiniAppServiceGroups(
      MiniAppInitDataInterceptor(app, origin: Uri.parse('file:///app/')),
    ).configureGroups(
      HttpServiceGroupBuilders({const HttpServiceGroup('notes'): local}),
    );
    expect(local.configuredBaseUrl, isNull);
  });

  test('the start policy, applied when its bean is made', () {
    final app = FakeTelegramWebApp();
    TelegramMiniAppClientConfiguration().miniAppStart(
      app,
      TelegramMiniAppProperties()..closingConfirmation = true,
    );
    expect(app.methods, [
      'expand',
      'disableVerticalSwipes',
      'enableClosingConfirmation',
    ]);
  });
}
