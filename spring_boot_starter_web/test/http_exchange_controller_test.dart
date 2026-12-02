// A controller implementing an HTTP service interface serves its calls, as
// Spring MVC maps @HttpExchange: the interface gives the routes, the
// controller's overrides add their own annotations.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_web/spring_auto_configuration.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  group('a @RestController implementing an @HttpExchange interface', () {
    final app = springBootTest(
      testApplication,
      properties: {'logging.level.root': 'off'},
    );

    test('serves the routes of the interface, under its URL', () async {
      final mvc = app.mockMvc;
      await mvc
          .get('/api/notes')
          .andExpect(
            status: 200,
            contentType: MediaType.applicationJson,
            json: [
              {'id': 1, 'text': 'first', 'done': false},
            ],
          );
      await mvc
          .get('/api/notes', params: {'done': 'true'})
          .andExpect(status: 200, json: isEmpty);
      await mvc
          .get('/api/notes/1')
          .andExpect(status: 200, json: containsPair('text', 'first'));
      await mvc.get('/api/notes/9').andExpect(status: 404);
    });

    test("the controller's annotations on its overrides count: "
        '@ResponseStatus, @Valid', () async {
      final mvc = app.mockMvc;
      await mvc
          .post('/api/notes', json: {'text': 'second'})
          .andExpect(status: 201, json: containsPair('text', 'second'));
      await mvc
          .post('/api/notes', json: {'text': ''})
          .andExpect(
            status: 400,
            contentType: MediaType.applicationProblemJson,
          );
      await mvc.delete('/api/notes/2').andExpect(status: 204);
    });

    test("@RateLimiter on the controller's override limits the call", () async {
      await webRunner(const ['spring.web.rate-limit.enabled=true'])
          .withAutoConfiguration(springBootStarterWebRateLimitAutoConfiguration)
          .runAsync((context) async {
            final mvc = MockMvc.of(context.context);
            MockRequestBuilder done() =>
                MockRequestBuilder(HttpMethod.post, '/api/notes/1/done')..with_(
                  FunctionRequestPostProcessor(
                    (request) => request..remoteAddress = '198.51.100.7',
                  ),
                );
            await mvc
                .perform(done())
                .andExpect(status: 200, json: containsPair('done', true));
            await mvc.perform(done()).andExpect(status: 429);
          });
    });

    test("only the call's method is mapped", () async {
      await app.mockMvc.put('/api/notes/1').andExpect(status: 405);
      await app.mockMvc
          .perform(MockRequestBuilder(HttpMethod.patch, '/api/notes'))
          .andExpect(status: 405);
    });

    test(
      'accept is what the route produces, contentType what it consumes',
      () async {
        await app.mockMvc
            .get('/api/notes/1', headers: {'Accept': 'text/plain'})
            .andExpect(status: 406);
        await app.mockMvc
            .post(
              '/api/notes',
              body: 'text',
              headers: {'Content-Type': 'text/plain'},
            )
            .andExpect(status: 415);
      },
    );
  });

  group('the mapping of @HttpExchange methods', () {
    RequestMappingHandlerMapping mapping(
      List<Object> classAnnotations,
      List<IntrospectedMethod<_Api>> methods,
    ) => RequestMappingHandlerMapping(
      beanFactory: DefaultListableBeanFactory()
        ..registerBeanDefinition(
          BeanDefinition<_Api>(
            name: 'api',
            create: (_) => _Api(),
            annotations: [const RestController(), ...classAnnotations],
            annotatedMethods: methods,
          ),
        ),
      writer: ResponseWriter(mapper: ObjectMapper()),
      environment: StandardEnvironment(),
    );

    IntrospectedMethod<_Api> method(
      String name,
      List<Object> annotations, {
      List<Object> declaringTypeAnnotations = const [],
    }) => IntrospectedMethod<_Api>(
      name,
      invoke: (bean, arguments) => name,
      annotations: annotations,
      declaringTypeAnnotations: declaringTypeAnnotations,
    );

    Matcher failsWith(String text) => throwsA(
      isA<StateError>().having((e) => e.message, 'message', contains(text)),
    );

    test('a call without a method is a GET, as the client sends it; the '
        "interface's method is the default", () {
      final mapped = mapping(const [], [
        method('plain', const [HttpExchange('/plain')]),
        method(
          'inherited',
          const [HttpExchange('/inherited')],
          declaringTypeAnnotations: const [
            HttpExchange.of(url: '/base', method: HttpMethod.put),
          ],
        ),
        method('own', const [PostExchange('/own')]),
      ])..afterPropertiesSet();
      expect(
        mapped.mappings,
        unorderedEquals([
          'GET /plain -> _Api.plain',
          'PUT /base/inherited -> _Api.inherited',
          'POST /own -> _Api.own',
        ]),
      );
    });

    test("the class's own @HttpExchange is the prefix, as on an "
        'interface', () {
      final mapped = mapping(
        const [HttpExchange('/own')],
        [
          method(
            'find',
            const [GetExchange('/items')],
            declaringTypeAnnotations: const [HttpExchange('/interface')],
          ),
        ],
      )..afterPropertiesSet();
      expect(mapped.mappings, ['GET /own/items -> _Api.find']);
    });

    test('a method with a mapping and an exchange annotation stops the '
        'start, as two mappings do', () {
      expect(
        mapping(const [], [
          method('both', const [GetMapping('/a'), GetExchange('/a')]),
        ]).afterPropertiesSet,
        failsWith('_Api.both has several mapping annotations'),
      );
    });

    test("the class's own @RequestMapping comes before the interface's "
        '@HttpExchange, as in Spring (the nearest wins)', () {
      final mapped = mapping(
        const [RequestMapping.of(path: '/api', method: HttpMethod.post)],
        [
          method(
            'find',
            const [HttpExchange('/items')],
            declaringTypeAnnotations: const [
              HttpExchange.of(url: '/notes', method: HttpMethod.put),
            ],
          ),
        ],
      )..afterPropertiesSet();
      expect(mapped.mappings, ['POST /api/items -> _Api.find']);
    });

    test("a whole URL is a client's and stops the start", () {
      expect(
        mapping(const [], [
          method('remote', const [GetExchange('https://other.example/a')]),
        ]).afterPropertiesSet,
        failsWith('a whole URL in @HttpExchange'),
      );
      expect(
        mapping(const [], [
          method(
            'remote',
            const [GetExchange('/a')],
            declaringTypeAnnotations: const [
              HttpExchange('http://other.example'),
            ],
          ),
        ]).afterPropertiesSet,
        failsWith('a whole URL in @HttpExchange'),
      );
    });
  });
}

final class _Api {}
