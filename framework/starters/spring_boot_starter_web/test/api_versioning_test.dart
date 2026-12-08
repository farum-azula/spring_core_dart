// The server's API versions, as Spring Framework 7.1 and Spring Boot 4.2:
// spring.mvc.apiversion.* (declarative), WebMvcConfigurer
// .configureApiVersioning (programmatic), the choice among fixed and
// baseline versions, the 400 problems, the deprecation headers and the
// build switch.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_web/spring_auto_configuration.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:test/test.dart';

import 'versioned_app/versioned_app.dart';

SpringApplication _application({bool versioning = true}) => SpringApplication(
  [versionedTestBeans],
  autoConfigurations: [
    springBootAutoConfiguration,
    springBootStarterLoggingAutoConfiguration,
    springBootStarterWebAutoConfiguration,
    if (versioning) springBootStarterWebApiVersionAutoConfiguration,
  ],
);

ApplicationContextRunner _runner({
  bool versioning = true,
  List<String> properties = const [],
}) {
  var runner = const ApplicationContextRunner()
      .withUserConfiguration(versionedTestBeans)
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
      .withAutoConfiguration(springBootStarterWebAutoConfiguration);
  if (versioning) {
    runner = runner.withAutoConfiguration(
      springBootStarterWebApiVersionAutoConfiguration,
    );
  }
  return runner.withPropertyValues(['logging.level.root=off', ...properties]);
}

Future<Object?> _startupFailure(ApplicationContextRunner runner) =>
    runner.runAsync((context) async => context.startupFailure);

void main() {
  group('declared: spring.mvc.apiversion.* with a header', () {
    final app = springBootTest(
      _application(),
      properties: {
        'logging.level.root': 'warn',
        'spring.mvc.apiversion.use.header': 'API-Version',
        'spring.mvc.apiversion.supported': '1.3, 1.6',
      },
    );

    Future<MvcResult> get(String path, [String? version]) => app.mockMvc.get(
      path,
      headers: {'API-Version': ?version},
    );

    test(
      "Spring's example: the highest mapping at or below the version",
      () async {
        expect((await get('/account/7', '1.0')).response.bodyText, 'any');
        expect((await get('/account/7', '1.1')).response.bodyText, '1.1');
        expect((await get('/account/7', '1.2')).response.bodyText, '1.2+');
        expect((await get('/account/7', '1.3')).response.bodyText, '1.2+');
        expect((await get('/account/7', '1.5')).response.bodyText, '1.5');
        expect((await get('/account/7', 'v1.5.0')).response.bodyText, '1.5');
      },
    );

    test(
      '1.6: the fixed 1.5 is the highest below it and not it, a 400',
      () async {
        final reply = await get('/account/7', '1.6');
        expect(reply.response.statusCode, 400);
        expect(
          reply.response.headers.contentType,
          MediaType.applicationProblemJson,
        );
        expect(reply.response.json, {
          'type': 'about:blank',
          'title': 'Bad Request',
          'status': 400,
          'detail': "Invalid API version: '1.6.0'.",
        });
      },
    );

    test(
      'a missing, invalid or unsupported version is a 400 problem',
      () async {
        final missing = await get('/account/7');
        expect(missing.response.statusCode, 400);
        expect(
          (missing.response.json! as Map)['detail'],
          'API version is required.',
        );
        final invalid = await get('/account/7', 'latest');
        expect(invalid.response.statusCode, 400);
        expect(
          (invalid.response.json! as Map)['detail'],
          "Invalid API version: 'latest'.",
        );
        final unsupported = await get('/account/7', '1.7');
        expect(unsupported.response.statusCode, 400);
        expect(
          (unsupported.response.json! as Map)['detail'],
          "Invalid API version: '1.7.0'.",
        );
      },
    );

    test(
      'a path no mapping takes stays a 404, with or without a version',
      () async {
        expect((await get('/nothing')).response.statusCode, 404);
        expect((await get('/nothing', 'nope')).response.statusCode, 404);
      },
    );

    test('a version on the class is that of the methods without one', () async {
      expect((await get('/reports', '2.0')).response.bodyText, 'reports 2.0+');
      expect(
        (await get('/reports/legacy', '1.0')).response.bodyText,
        'legacy 1.0',
      );
      // Nothing of /reports is at or below 1.0: no handler, as Spring.
      expect((await get('/reports', '1.0')).response.statusCode, 404);
    });

    test(
      'the versions of the mappings are supported; the router lists them',
      () {
        final router = app.getBean<RequestMappingHandlerMapping>();
        final strategy =
            router.apiVersionStrategy! as DefaultApiVersionStrategy;
        expect(strategy.mappedVersions.map((v) => '$v'), [
          '1.0.0',
          '1.1.0',
          '1.2.0',
          '1.5.0',
          '2.0.0',
        ]);
        expect(strategy.supportedVersions.map((v) => '$v'), ['1.3.0', '1.6.0']);
        expect(
          router.mappings,
          contains(
            'GET /account/{id} version 1.2.0+ -> AccountController.account12',
          ),
        );
      },
    );

    test('a CORS pre-flight needs no version', () async {
      final reply = await app.mockMvc.perform(
        MockRequestBuilder(HttpMethod.options, '/account/7')
          ..headers['Origin'] = 'https://shop.example'
          ..headers['Access-Control-Request-Method'] = 'GET',
      );
      expect(reply.response.statusCode, isNot(400));
    });
  });

  group('programmatic: WebMvcConfigurer.configureApiVersioning', () {
    final app = springBootTest(
      _application(),
      properties: {
        'logging.level.root': 'warn',
        'test.api-versioning.programmatic': 'true',
      },
    );

    test('a query parameter, a default version', () async {
      final versioned = await app.mockMvc.get(
        '/account/7',
        params: {'version': '1.5'},
      );
      expect(versioned.response.bodyText, '1.5');
      // Without one: the default 1.0, so the mapping without a version.
      final defaulted = await app.mockMvc.get('/account/7');
      expect(defaulted.response.bodyText, 'any');
    });

    test('a deprecated version gets Deprecation, Sunset and Link', () async {
      final reply = await app.mockMvc.get(
        '/account/7',
        params: {'version': '1.1'},
      );
      expect(reply.response.bodyText, '1.1');
      expect(reply.response.headers['Deprecation'], '@1767225600');
      expect(
        reply.response.headers['Sunset'],
        'Thu, 01 Jul 2027 00:00:00 GMT',
      );
      expect(
        reply.response.headers['Link'],
        '<https://api.example/sunset>; rel="sunset"; type="text/html"',
      );
      final current = await app.mockMvc.get(
        '/account/7',
        params: {'version': '1.5'},
      );
      expect(current.response.headers['Deprecation'], isNull);
    });
  });

  group('the build switch and the start', () {
    test(
      'a version on a mapping without the version routing stops the start',
      () async {
        final failure = await _startupFailure(_runner(versioning: false));
        expect('$failure', contains("has version: '1.1'"));
        expect('$failure', contains('spring.mvc.apiversion.enabled: true'));
      },
    );

    test(
      'spring.mvc.apiversion.* without the version routing stops the start',
      () async {
        final failure = await _startupFailure(
          _runner(
            versioning: false,
            properties: ['spring.mvc.apiversion.use.header=API-Version'],
          ),
        );
        expect('$failure', contains('spring.mvc.apiversion.enabled: true'));
      },
    );

    test(
      'the routing without a resolver: the versioned mappings stop the start',
      () async {
        final failure = await _startupFailure(_runner());
        expect('$failure', contains("has version: '1.1'"));
      },
    );

    test('settings without a resolver stop the start, as in Spring', () async {
      final failure = await _startupFailure(
        _runner(properties: ['spring.mvc.apiversion.default=1.0']),
      );
      expect('$failure', contains('no ApiVersionResolver provided'));
    });

    test('required with a default version stops the start', () async {
      final failure = await _startupFailure(
        _runner(
          properties: [
            'spring.mvc.apiversion.use.header=API-Version',
            'spring.mvc.apiversion.required=true',
            'spring.mvc.apiversion.default=1.0',
          ],
        ),
      );
      expect('$failure', contains('versionRequired cannot be set to true'));
    });

    test('a version the parser cannot read stops the start', () async {
      final failure = await _startupFailure(
        _runner(properties: ['spring.mvc.apiversion.use.path-segment=0'])
            .withBean<ApiVersionParser>(
              _DigitsOnly.new,
            ),
      );
      expect(
        '$failure',
        contains('is not a version the ApiVersionParser reads'),
      );
    });
  });
}

// Reads `1` but not `1.1`: the mappings' versions fail it.
final class _DigitsOnly implements ApiVersionParser {
  @override
  Comparable<Object?> parseVersion(String version) => int.parse(version);
}
