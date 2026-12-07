// Anthropic for real: the Messages API with a key of yours. Skipped unless
// ANTHROPIC_LIVE is set; the key comes from ANTHROPIC_API_KEY:
//
//   ANTHROPIC_LIVE=1 ANTHROPIC_API_KEY=... dart test test/live/anthropic_live_test.dart
//
// The key in x-api-key (and an OAuth access token as a Bearer token), a
// call, a stream, the tool loop with the model's thinking, entity<T>(),
// a session whose window cuts its history while the model thinks (its
// thinking blocks are not replayed after a changed history), and the web
// search tool with and without allowed callers. A few cents a run: the
// smallest models, short answers.
@Tags(['live'])
library;

import 'dart:async';
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../app/tools_app.dart';
import '../spring_gen/app/tools_app.spring.dart';

final _live = Platform.environment['ANTHROPIC_LIVE'] != null;
final String _key = Platform.environment['ANTHROPIC_API_KEY'] ?? '';

// The test application's introspected classes (Book), none of its beans.
final _classes = BeanModule(
  'classes',
  const [],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

// The headers of every request to Anthropic, as they leave.
final _sent = <HttpHeaders>[];

// The headers a request leaves the client with (the key, the token).
final class _Recorder implements RestClientHttpServiceGroupConfigurer, Ordered {
  @override
  int get order => Ordered.lowestPrecedence;

  @override
  void configureGroups(HttpServiceGroupBuilders groups) => groups
      .filterByName(['anthropic'])
      .forEachClient(
        (group, builder) => builder.requestInterceptor(
          StreamingClientHttpRequestInterceptor.of((request, body, execution) {
            _sent.add(request.headers.copy());
            return execution.execute(request, body);
          }),
        ),
      );
}

ApplicationContextRunner _anthropic({
  String model = 'claude-haiku-5-5',
  List<String> properties = const [],
  Map<String, String>? environment,
}) => const ApplicationContextRunner()
    .withUserConfiguration(_classes)
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiSessionAutoConfiguration)
    .withPropertyValues([
      'spring.ai.model.chat=anthropic',
      'spring.ai.anthropic.chat.model=$model',
      'spring.ai.anthropic.chat.max-tokens=2048',
      'spring.ai.session.enabled=true',
      ...properties,
    ])
    .withSystemEnvironment(environment ?? {'ANTHROPIC_API_KEY': _key})
    .withBean<RestClientHttpServiceGroupConfigurer>(_Recorder.new)
    .withBean<SessionRepository>(InMemorySessionRepository.new);

Future<void> _withChat(
  Future<void> Function(ChatClient chat, AssertableApplicationContext context)
  body, {
  String model = 'claude-haiku-5-5',
  List<String> properties = const [],
  Map<String, String>? environment,
}) =>
    _anthropic(
      model: model,
      properties: properties,
      environment: environment,
    ).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await body(context.getBean<ChatClientBuilder>().build(), context);
    });

void main() {
  const timeout = Timeout(Duration(minutes: 3));
  setUp(_sent.clear);

  test(
    'a call with the key in x-api-key: the answer, its usage and model',
    () => _withChat((chat, _) async {
      final response = await chat
          .prompt('Reply with the single word: pong')
          .call()
          .chatResponse();
      expect(response!.text.toLowerCase(), contains('pong'));
      expect(response.metadata.usage.promptTokens, greaterThan(0));
      expect(response.metadata.model, startsWith('claude-haiku-5-5'));
      expect(_sent.single['x-api-key'], _key);
      expect(_sent.single['authorization'], isNull);
    }),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'an OAuth access token in ANTHROPIC_AUTH_TOKEN: a Bearer token, not '
    'x-api-key',
    () => _withChat(
      (chat, _) async {
        final answer = await chat
            .prompt('Reply with the single word: pong')
            .call()
            .content();
        expect(answer!.toLowerCase(), contains('pong'));
        expect(_sent.single['authorization'], 'Bearer $_key');
        expect(_sent.single['x-api-key'], isNull);
        // The OAuth beta is added by an interceptor after this recorder's
        // place in the chain: api_key_test checks it on the transport.
      },
      environment: {'ANTHROPIC_AUTH_TOKEN': _key},
    ),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'a stream: the answer in pieces',
    () => _withChat((chat, _) async {
      final pieces = await chat
          .prompt('Count from 1 to 5, separated by commas.')
          .stream()
          .content()
          .toList();
      expect(pieces.length, greaterThan(1));
      expect(pieces.join(), contains('3'));
    }),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'the tool loop, the model thinking between the calls: the thinking '
    'sent back with its signature, the result in the answer',
    () => _withChat(
      (chat, _) async {
        final calls = <String>[];
        final weather = FunctionToolCallback<Map<String, Object?>, String>(
          name: 'currentWeather',
          description: 'The current weather of a city',
          inputSchema: const {
            'type': 'object',
            'properties': {
              'city': {'type': 'string', 'description': 'The city'},
            },
            'required': ['city'],
          },
          function: (input, _) {
            calls.add('${input['city']}');
            return 'Sunny, 21 degrees Celsius';
          },
        );
        final answer = await chat
            .prompt('What is the weather in Paris now? Use the tool.')
            .tools([weather])
            .call()
            .content();
        expect(calls, isNotEmpty);
        expect(calls.first.toLowerCase(), contains('paris'));
        expect(answer, contains('21'));
      },
      properties: ['spring.ai.anthropic.chat.thinking.type=adaptive'],
    ),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'entity<T>(): from the format instructions, checked against the '
    "schema, and with Anthropic's own structured output",
    () => _withChat((chat, _) async {
      final book = await chat
          .prompt('The novel Dune by Frank Herbert: its ISBN and title.')
          .call()
          .entity<Book>(validateSchema: true);
      expect(book.title.toLowerCase(), contains('dune'));
      final native = await chat
          .prompt('The novel Emma by Jane Austen: its ISBN and title.')
          .call()
          .entity<Book>(useProviderStructuredOutput: true);
      expect(native.title.toLowerCase(), contains('emma'));
    }),
    skip: !_live,
    timeout: timeout,
  );

  test(
    "a session's window cuts its history while the model thinks: every "
    'turn is accepted (no thinking block replayed after a changed '
    'history), and the next turn still knows the last',
    () => _withChat(
      (chat, context) async {
        final sessions = context.getBean<SessionService>();
        await sessions.create(CreateSessionRequest(id: 'live-thinking'));
        final remembering = chat.mutate().defaultAdvisors([
          SessionMemoryAdvisor(sessions, eventFilter: EventFilter.lastN(2)),
        ]).build();
        const params = {
          SessionMemoryAdvisor.sessionIdContextKey: 'live-thinking',
        };
        for (final line in [
          'My favourite colour is green. Just say ok.',
          'My favourite number is 7. Just say ok.',
          'My favourite city is Lisbon. Just say ok.',
        ]) {
          await remembering
              .prompt(line)
              .advisors([], params: params)
              .call()
              .content();
        }
        final answer = await remembering
            .prompt('What is my favourite city? Reply with the city only.')
            .advisors([], params: params)
            .call()
            .content();
        expect(answer, contains('Lisbon'));
      },
      model: 'claude-sonnet-5-5',
      properties: ['spring.ai.anthropic.chat.thinking.type=adaptive'],
    ),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'the web search tool with allowed callers [direct]: an answer from the '
    'web, on a model without programmatic tool calling too',
    () => _withChat(
      (chat, _) async {
        final answer = await chat
            .prompt(
              'Search the web: what is the capital of Portugal? '
              'Reply with the city only.',
            )
            .call()
            .content();
        expect(answer, contains('Lisbon'));
      },
      model: 'claude-haiku-4-5-20251001',
      properties: [
        'spring.ai.anthropic.chat.web-search-tool.allowed-callers=direct',
        'spring.ai.anthropic.chat.web-search-tool.max-uses=1',
      ],
    ),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'the web search tool without allowed callers on a model without '
    'programmatic tool calling: Anthropic refuses it (its default caller '
    'is code execution)',
    () => _withChat(
      (chat, _) async {
        await expectLater(
          chat
              .prompt('Search the web: what is the capital of Portugal?')
              .call()
              .content(),
          throwsA(anything),
        );
      },
      model: 'claude-haiku-4-5-20251001',
      properties: ['spring.ai.anthropic.chat.web-search-tool.max-uses=1'],
    ),
    skip: !_live,
    timeout: timeout,
  );
}
