// The start-up check of the AI keys of a client application: each key
// property that is set warned about once, saying what whoever has the
// app can do with it (the modules' keys, a key shared by two modules,
// a key property of a module that is not in the build), and nothing on a
// server.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

ApplicationContextRunner _runner(List<String> properties) =>
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiMistralAiAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiMistralAiEmbeddingAutoConfiguration,
        )
        .withPropertyValues([
          // Two chat models and no main one: no ChatClientBuilder.
          'spring.ai.chat.client.enabled=false',
          ...properties,
        ])
        .withBean<HttpTransport>(MockHttpTransport.new);

void main() {
  final logs = captureLogs();

  test('in a client application each key that is set is warned about '
      'once, with what whoever has the app can do with it', () async {
    await _runner([
      'spring.ai.anthropic.api-key=sk-ant',
      'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
      'spring.ai.mistralai.api-key=mk-shared',
      'spring.ai.mistralai.chat.api-key= ',
      'spring.ai.mistralai.embedding.model=mistral-embed',
      'spring.ai.openai.api-key=sk-not-in-the-build',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final startup = AiApiKeyStartup(
        context.context.getBeansOfType<AiApiKeyContributor>().values,
        environment: context.environment,
        isClientApplication: true,
      );
      expect(startup.warnings, hasLength(3));
      expect(startup.warnings[0], startsWith('spring.ai.anthropic.api-key '));
      expect(
        startup.warnings,
        contains(
          allOf(
            startsWith('spring.ai.anthropic.api-key ships in this application'),
            contains("call Anthropic's API on your account"),
          ),
        ),
      );
      expect(
        startup.warnings.where((w) => w.startsWith('spring.ai.mistralai.')),
        [
          allOf(
            startsWith('spring.ai.mistralai.api-key ships in this application'),
            contains("call Mistral AI's API on your workspace"),
          ),
        ],
      );
      expect(
        startup.warnings.last,
        allOf(
          startsWith('spring.ai.openai.api-key ships in this application'),
          contains('call its AI service on your account'),
        ),
      );
      expect(
        logs.atLevel(SpringLogLevel.warning).map((r) => r.message),
        containsAll(startup.warnings),
      );
    });
  });

  test(
    'on a server nothing is checked: the bean warns about nothing',
    () async {
      await _runner([
        'spring.ai.anthropic.api-key=sk-ant',
        'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
      ]).runAsync((context) async {
        expect(context.getBean<AiApiKeyStartup>().warnings, isEmpty);
        expect(
          AiApiKeyStartup(
            context.context.getBeansOfType<AiApiKeyContributor>().values,
            environment: context.environment,
          ).warnings,
          isEmpty,
        );
      });
      expect(logs.atLevel(SpringLogLevel.warning), isEmpty);
    },
  );

  test('without keys, nothing is warned about', () {
    final startup = AiApiKeyStartup(
      [
        const AiApiKeyContributor.of([
          AiApiKey('spring.ai.anthropic.api-key', null, consequence: 'x'),
          AiApiKey('spring.ai.openai.api-key', '  ', consequence: 'x'),
        ]),
      ],
      environment: StandardEnvironment(),
      isClientApplication: true,
    );
    expect(startup.warnings, isEmpty);
  });
}
