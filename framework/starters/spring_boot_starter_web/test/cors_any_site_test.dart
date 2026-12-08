// A pattern that takes any site ("*", "https://*") echoes the origin of
// whatever page calls. With credentials any site could read the answers
// with the user's cookies, so this framework refuses it where Spring
// allows it: a handler's @CrossOrigin, the WebMvcConfigurer mappings and a
// UrlBasedCorsConfigurationSource bean fail the start, as "*" in the
// origins already did; a source deciding per request fails the request.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:test/test.dart';

final class _Api {
  String get() => 'api';
}

BeanDefinition<_Api> _controller(List<Object> classAnnotations) =>
    BeanDefinition<_Api>(
      name: 'api',
      create: (_) => _Api(),
      annotations: [const RestController(), ...classAnnotations],
      annotatedMethods: [
        IntrospectedMethod<_Api>(
          'get',
          invoke: (bean, arguments) => bean.get(),
          annotations: const [GetMapping('/api/x')],
        ),
      ],
    );

RequestMappingHandlerMapping _mapping(
  List<Object> classAnnotations, {
  CorsConfigurationSource? bean,
  CorsConfigurationSource? mappings,
}) => RequestMappingHandlerMapping(
  beanFactory: DefaultListableBeanFactory()
    ..registerBeanDefinition(_controller(classAnnotations)),
  writer: ResponseWriter(mapper: ObjectMapper()),
  environment: StandardEnvironment(),
  corsConfigurationSource: bean,
  corsSource: mappings,
);

UrlBasedCorsConfigurationSource _source(CorsConfiguration config) =>
    UrlBasedCorsConfigurationSource()
      ..registerCorsConfiguration('/api/**', config);

Matcher _failsWith(String text) => throwsA(
  isA<StateError>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  group('@CrossOrigin', () {
    for (final pattern in ['*', 'https://*', '*://*']) {
      test('originPatterns "$pattern" with allowCredentials fails the '
          'start', () {
        expect(
          _mapping([
            CrossOrigin(originPatterns: [pattern], allowCredentials: true),
          ]).afterPropertiesSet,
          _failsWith(
            '@CrossOrigin(allowCredentials: true) needs origins or '
            'originPatterns that name the sites',
          ),
        );
      });
    }

    test('originPatterns "*" with allowPrivateNetwork fails the start', () {
      expect(
        _mapping([
          const CrossOrigin(originPatterns: ['*'], allowPrivateNetwork: true),
        ]).afterPropertiesSet,
        _failsWith('@CrossOrigin(allowPrivateNetwork: true) needs origins'),
      );
    });

    test('a pattern that names the sites starts with credentials and echoes '
        'only those sites', () {
      final mapping = _mapping([
        const CrossOrigin(
          originPatterns: ['https://*.shop.example'],
          allowCredentials: true,
        ),
      ])..afterPropertiesSet();
      final config = mapping.corsConfigurationFor(
        MockServerHttpRequest(HttpMethod.get, '/api/x'),
      )!;
      expect(config.checkOrigin('https://eu.shop.example'), isNotNull);
      expect(config.checkOrigin('https://evil.example'), isNull);
    });

    test('"*" without credentials still starts', () {
      expect(
        _mapping([
          const CrossOrigin(originPatterns: ['*']),
        ]).afterPropertiesSet,
        returnsNormally,
      );
    });
  });

  group('global rules known at startup', () {
    for (final (name, config) in [
      (
        'origins "*"',
        CorsConfiguration(allowedOrigins: ['*'], allowCredentials: true),
      ),
      (
        'originPatterns "*"',
        CorsConfiguration(allowedOriginPatterns: ['*'], allowCredentials: true),
      ),
      (
        'originPatterns "https://*"',
        CorsConfiguration(
          allowedOriginPatterns: ['https://*'],
          allowCredentials: true,
        ),
      ),
    ]) {
      test('the corsConfigurationSource bean with $name and credentials '
          'fails the start, not each request', () {
        expect(
          _mapping(const [], bean: _source(config)).afterPropertiesSet,
          _failsWith('CORS of corsConfigurationSource for /api/**'),
        );
      });

      test('the WebMvcConfigurer mappings with $name and credentials fail '
          'the start', () {
        expect(
          _mapping(const [], mappings: _source(config)).afterPropertiesSet,
          _failsWith('CORS of WebMvcConfigurer.addCorsMappings for /api/**'),
        );
      });
    }

    test('a source deciding per request is refused per request', () {
      final mapping = _mapping(
        const [],
        bean: _PerRequest(
          CorsConfiguration(
            allowedOriginPatterns: ['*'],
            allowCredentials: true,
          ),
        ),
      )..afterPropertiesSet();
      final config = mapping.corsConfigurationFor(
        MockServerHttpRequest(HttpMethod.get, '/api/x'),
      )!;
      expect(
        () => config.checkOrigin('https://evil.example'),
        _failsWith('pattern that takes any site'),
      );
    });
  });

  test('without CORS rules a request from another site gets no CORS '
      'answer', () {
    final mapping = _mapping(const [])..afterPropertiesSet();
    for (final request in [
      MockServerHttpRequest(HttpMethod.get, '/api/x')
        ..headers.set('Origin', 'https://evil.example'),
      MockServerHttpRequest(HttpMethod.options, '/api/x')
        ..headers.set('Origin', 'https://evil.example')
        ..headers.set('Access-Control-Request-Method', 'GET'),
    ]) {
      expect(mapping.corsConfigurationFor(request), isNull);
    }
  });
}

final class _PerRequest implements CorsConfigurationSource {
  _PerRequest(this.config);
  final CorsConfiguration config;

  @override
  CorsConfiguration? getCorsConfiguration(ServerHttpRequest request) => config;
}
