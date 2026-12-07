// Spring AI's small advisors: the guard that answers instead of the model,
// and the logger of requests and responses.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

void main() {
  group('SafeGuardAdvisor', () {
    test(
      'a sensitive word: the guard answers, the model is not called',
      () async {
        final model = MockChatModel()..respond('Sure.');
        final chat =
            ChatClient.builder(
              model,
            ).defaultAdvisors([
              const SafeGuardAdvisor(['Password']),
            ]).build();
        final response = await chat
            .prompt('What is the admin password?')
            .call()
            .chatResponse();
        expect(response!.text, SafeGuardAdvisor.defaultFailureResponse);
        expect(GuardrailRefusal.isRefusal(response), isTrue);
        expect(
          response.result!.metadata.category,
          FinishReasonCategory.filtered,
        );
        expect(model.prompts, isEmpty);
        final streamed = await chat
            .prompt('my password')
            .stream()
            .content()
            .join();
        expect(streamed, SafeGuardAdvisor.defaultFailureResponse);
        expect(await chat.prompt('A book?').call().content(), 'Sure.');
      },
    );
  });

  group('SimpleLoggerAdvisor', () {
    test('the request and the whole response at debug', () async {
      final lines = <String>[];
      SpringLog.setLevel('spring.ai.chat.client.advisor', SpringLogLevel.debug);
      final stop = SpringLog.listen((record) => lines.add(record.message));
      addTearDown(() {
        stop();
        SpringLog.resetLevels();
      });
      final model = MockChatModel()..respondStream(['Du', 'ne']);
      await ChatClient.builder(model)
          .defaultAdvisors([const SimpleLoggerAdvisor()])
          .build()
          .prompt('A book?')
          .stream()
          .content()
          .join();
      expect(lines.first, startsWith('request: '));
      expect(lines.first, contains('A book?'));
      expect(lines.last, startsWith('response: '));
      expect(lines.last, contains('Dune'));
    });
  });
}
