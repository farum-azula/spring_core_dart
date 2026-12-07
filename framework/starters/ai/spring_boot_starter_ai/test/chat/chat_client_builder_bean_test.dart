// The ChatClientBuilder bean without a chat model: the application starts
// (embeddings alone, an MCP server alone), and a builder asked for fails
// saying what to set; with a model it builds.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _runner = ApplicationContextRunner();

ApplicationContextRunner _ai() => _runner
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration);

void main() {
  test('without a chat model the application starts; a builder asked for '
      'fails naming spring.ai.model.chat', () async {
    await _ai().runAsync((context) async {
      expect(context.startupFailure, isNull);
      expect(
        () => context.getBean<ChatClientBuilder>(),
        throwsA(
          predicate(
            (Object e) => '$e'.contains('spring.ai.model.chat'),
            'an error naming spring.ai.model.chat',
          ),
        ),
      );
    });
  });

  test('with a chat model a builder builds a client on it', () async {
    final model = MockChatModel()..respond('Dune');
    await _ai().withBean<ChatModel>(() => model).runAsync((context) async {
      final chat = context.getBean<ChatClientBuilder>().build();
      expect(await chat.prompt('A book').call().content(), 'Dune');
    });
  });
}
