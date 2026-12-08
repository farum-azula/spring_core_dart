// The Mini App's server side (APP-2, APP-4, APP-5, APP-7, HOST-5): the
// filter answers 401 without valid init data and runs a valid request
// with the user's TelegramAuthentication (the bot's mappers) in a
// telegramUpdate scope of its own; the controllers' arguments; the
// address and the buttons; the menu button; TelegramTester.initData.
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Chain implements WebFilterChain {
  final seen = <String>[];
  Authentication? authentication;
  TelegramUser? scoped;

  @override
  Future<void> doFilter(
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async {
    seen.add(request.path);
    authentication = SecurityContextHolder.getContext().authentication;
    if (authentication != null) {
      scoped = currentTelegramUser();
    }
  }
}

final class _Moderators implements TelegramAuthoritiesMapper {
  @override
  Iterable<GrantedAuthority> authoritiesOf(
    TelegramUser user,
    BotContext? context,
  ) => [SimpleGrantedAuthority('ROLE_MODERATOR')];
}

void main() {
  captureLogs();
  final tester = TelegramTester();
  const ada = TelegramTester.defaultUser;

  MiniAppAuthentication authentication({DateTime Function()? now}) =>
      MiniAppAuthentication(
        TelegramInitDataVerifier(
          BotToken(TelegramTester.token),
          now: now,
        ),
        SenderAuthenticationConverter([
          ...TelegramAuthoritiesMapper.defaults(admins: {ada.id}),
          _Moderators(),
        ]),
      );

  MiniAppAuthenticationFilter filter({
    DateTime Function()? now,
    bool refuseWithout = true,
  }) => MiniAppAuthenticationFilter(
    authentication(now: now),
    refuseWithout: refuseWithout,
  );

  Future<(MockServerHttpResponse, _Chain, ServerHttpRequest)> call(
    MiniAppAuthenticationFilter filter,
    String path, {
    String? authorization,
  }) async {
    final headers = HttpHeaders();
    if (authorization != null) {
      headers.set('Authorization', authorization);
    }
    final request = MockServerHttpRequest(
      HttpMethod.get,
      path,
      headers: headers,
    );
    final response = MockServerHttpResponse();
    final chain = _Chain();
    await filter.doFilter(request, response, chain);
    return (response, chain, request);
  }

  group('the filter', () {
    test('without init data, or with bad: 401, no controller', () async {
      const otherToken = '654321:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw';
      for (final authorization in [
        null,
        'Bearer x',
        'tma ',
        'tma ${tester.initData(signedWith: otherToken)}',
      ]) {
        final (response, chain, _) = await call(
          filter(),
          '/api/notes',
          authorization: authorization,
        );
        expect(response.statusCode, 401, reason: authorization);
        expect(response.headers['WWW-Authenticate'], 'tma');
        expect(chain.seen, isEmpty);
      }
    });

    test('expired init data: 401', () async {
      final (response, chain, _) = await call(
        filter(now: () => DateTime.now().add(const Duration(hours: 2))),
        '/api/notes',
        authorization: 'tma ${tester.initData()}',
      );
      expect(response.statusCode, 401);
      expect(chain.seen, isEmpty);
    });

    test("valid: the user's authentication, scope and init data", () async {
      final (response, chain, request) = await call(
        filter(),
        '/api/notes',
        authorization: 'tma ${tester.initData(startParam: 'notes')}',
      );
      expect(chain.seen, ['/api/notes']);
      final authentication = chain.authentication! as TelegramAuthentication;
      expect(authentication.principal.id, ada.id);
      expect(
        authentication.authorities.map((a) => a.authority).toSet(),
        {'ROLE_USER', 'ROLE_ADMIN', 'ROLE_MODERATOR'},
      );
      expect(chain.scoped?.id, ada.id);
      final data =
          request.attributes[MiniAppAuthenticationFilter.attribute]!
              as TelegramInitData;
      expect(data.startParam, 'notes');
      expect(SecurityContextHolder.getContext().authentication, isNull);
    });

    test("without the bot's token every request is 401", () async {
      final withoutToken = MiniAppAuthenticationFilter(
        MiniAppAuthentication(null, SenderAuthenticationConverter(const [])),
      );
      final (response, chain, _) = await call(
        withoutToken,
        '/api/notes',
        authorization: 'tma ${tester.initData()}',
      );
      expect(response.statusCode, 401);
      expect(chain.seen, isEmpty);
    });

    test("in Spring Security's chain: without init data, it goes on", () async {
      final inChain = filter(refuseWithout: false);
      final (response, chain, _) = await call(inChain, '/api/notes');
      expect(chain.seen, ['/api/notes']);
      expect(chain.authentication, isNull);
      final (refused, _, _) = await call(
        inChain,
        '/api/notes',
        authorization: 'tma query_id=1',
      );
      expect(refused.statusCode, 401);
      final (_, signed, _) = await call(
        inChain,
        '/api/notes',
        authorization: 'tma ${tester.initData()}',
      );
      expect(signed.authentication, isA<TelegramAuthentication>());
    });

    test('another path is left alone', () async {
      final (_, chain, _) = await call(filter(), '/index.html');
      expect(chain.seen, ['/index.html']);
      expect(chain.authentication, isNull);
      final (_, exact, _) = await call(filter(), '/api');
      expect(exact.seen, isEmpty);
      final (_, other, _) = await call(filter(), '/apis');
      expect(other.seen, ['/apis']);
    });
  });

  group('the arguments', () {
    const resolver = MiniAppArgumentResolver();

    MethodParameter parameter<T>(
      String name, {
      List<Object> annotations = const [],
      bool nullable = false,
    }) {
      final method = IntrospectedMethod<Object>(
        'endpoint',
        invoke: (_, _) => null,
        parameters: [
          IntrospectedParameter(
            name,
            type: ClassType<T>(nullable: nullable),
            annotations: annotations,
          ),
        ],
      );
      return HandlerMethod(
        beanName: 'notes',
        beanTypeName: 'NotesController',
        method: method,
        classAnnotations: const [],
        beanFactory: DefaultListableBeanFactory(),
      ).parameters.single;
    }

    test('init data, the principal, the authentication', () async {
      final request = MockServerHttpRequest(HttpMethod.get, '/api/notes');
      final data = TelegramInitData.unverified(tester.initData());
      request.attributes[MiniAppAuthenticationFilter.attribute] = data;
      final user = TelegramUser.of(ada);
      final authentication = TelegramAuthentication(user, const []);
      final principal = parameter<TelegramUser>(
        'user',
        annotations: const [AuthenticationPrincipal()],
      );
      expect(resolver.supportsParameter(principal), isTrue);
      expect(
        resolver.supportsParameter(parameter<TelegramUser>('user')),
        isFalse,
      );
      await SecurityContextHolder.runWithContext(() async {
        final response = MockServerHttpResponse();
        expect(
          resolver.resolveArgument(
            parameter<TelegramInitData>('data'),
            request,
            response,
          ),
          same(data),
        );
        expect(
          resolver.resolveArgument(principal, request, response),
          same(user),
        );
        expect(
          resolver.resolveArgument(
            parameter<TelegramAuthentication>('authentication'),
            request,
            response,
          ),
          same(authentication),
        );
      }, SecurityContextImpl()..authentication = authentication);
    });

    test('outside the Mini App: null, or 401 when it cannot be', () {
      final request = MockServerHttpRequest(HttpMethod.get, '/other');
      final response = MockServerHttpResponse();
      expect(
        resolver.resolveArgument(
          parameter<TelegramInitData>('data', nullable: true),
          request,
          response,
        ),
        isNull,
      );
      expect(
        () => resolver.resolveArgument(
          parameter<TelegramInitData>('data'),
          request,
          response,
        ),
        throwsA(
          isA<ResponseStatusException>().having(
            (e) => e.statusCode,
            'status',
            HttpStatus.unauthorized,
          ),
        ),
      );
    });
  });

  group('TelegramMiniApp', () {
    test('the address of a path, the buttons', () {
      const miniApp = TelegramMiniApp('https://notes.example.com/');
      expect(
        '${miniApp.address('/notes?tab=done')}',
        'https://notes.example.com/notes?tab=done',
      );
      expect(miniApp.inlineButton('Open', path: '/notes').toJson(), {
        'text': 'Open',
        'web_app': {'url': 'https://notes.example.com/notes'},
      });
      expect(
        miniApp.keyboardButton('Open').webApp?.url,
        'https://notes.example.com/',
      );
      expect(miniApp.menuButton('Notes').toJson(), {
        'type': 'web_app',
        'text': 'Notes',
        'web_app': {'url': 'https://notes.example.com/'},
      });
    });

    test('a button without the address names the property', () {
      expect(
        () => const TelegramMiniApp(null).inlineButton('Open'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('spring.telegram.mini-app.url'),
          ),
        ),
      );
    });
  });

  group('the menu button', () {
    late FakeTelegram telegram;

    MiniAppMenuButtonRegistrar registrar({
      String? url = 'https://notes.example.com',
      bool enabled = true,
    }) {
      telegram = FakeTelegram();
      return MiniAppMenuButtonRegistrar(
        TelegramMessageHandler(
          beanFactory: DefaultListableBeanFactory(),
          client: TelegramClient(telegram),
          routers: [BotRouter()..command('/start', (_) => 'Hi')],
        )..afterPropertiesSet(),
        TelegramMiniApp(url),
        enabled: enabled,
        text: 'Notes',
      )..afterPropertiesSet();
    }

    test('set where it differs', () async {
      final menu = registrar();
      telegram.answers['getChatMenuButton'] = {
        'ok': true,
        'result': {'type': 'default'},
      };
      await menu.run(ApplicationArguments(const []));
      expect(telegram.callsOf('setChatMenuButton').single, {
        'menu_button': {
          'type': 'web_app',
          'text': 'Notes',
          'web_app': {'url': 'https://notes.example.com'},
        },
      });
      telegram.methods.clear();
      telegram.answers['getChatMenuButton'] = {
        'ok': true,
        'result': {
          'type': 'web_app',
          'text': 'Notes',
          'web_app': {'url': 'https://notes.example.com'},
        },
      };
      await menu.run(ApplicationArguments(const []));
      expect(telegram.methods, ['getChatMenuButton']);
    });

    test('without the address the start stops; off sets nothing', () async {
      expect(
        () => registrar(url: null),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('needs spring.telegram.mini-app.url'),
          ),
        ),
      );
      final off = registrar(url: null, enabled: false);
      await off.run(ApplicationArguments(const []));
      expect(telegram.methods, isEmpty);
    });
  });

  test('the module: its beans, the bot security, the front', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterTelegramSecurityAutoConfiguration,
        )
        .withAutoConfiguration(
          springBootStarterTelegramMiniAppServerAutoConfiguration,
        )
        .withPropertyValues([
          'spring.telegram.bot.token=${TelegramTester.token}',
          'spring.telegram.mini-app.url=https://notes.example.com',
          'spring.telegram.mini-app.path=/app-api',
          'spring.telegram.mini-app.static-location=build/front/',
        ])
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final authentication = context.getBean<MiniAppAuthentication>();
          expect(authentication.path, '/app-api');
          expect(authentication.verifier, isNotNull);
          expect(
            context.getBean<MiniAppAuthenticationFilter>().authentication,
            same(authentication),
          );
          expect(
            context.getBean<TelegramMiniApp>().url,
            'https://notes.example.com',
          );
          expect(context.getBean<StaticResourceLocations>().locations, [
            'file:build/front/',
          ]);
          expect(context.getBean<MiniAppArgumentResolver>(), isNotNull);
        });
  });
}
