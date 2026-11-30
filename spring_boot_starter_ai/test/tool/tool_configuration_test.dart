// The tools' auto-configuration: the manager from spring.ai.tools.*, the
// confirmation flag, the tools named and the policy beans together, and
// the clients' own tool loop on that manager (or none).
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

ToolCallPart _call(String name) =>
    ToolCallPart(id: name, name: name, arguments: '{}');

void main() {
  final runner = const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterAiAutoConfiguration)
      .withBean<ChatModel>(MockChatModel.new);

  test('the manager of the properties', () async {
    await runner
        .withPropertyValues([
          'spring.ai.tools.limits.max-calls-per-tool-default=3',
          'spring.ai.tools.limits.max-calls-per-tool.search=-1',
          'spring.ai.tools.limits.max-total-tool-calls=-1',
          'spring.ai.tools.limits.on-limit-exceeded=return-error-response',
          'spring.ai.tools.confirmation.tools=deleteFile',
        ])
        .withBean<ToolCallConfirmationPolicy>(
          () => ToolCallConfirmationPolicy((call, _) => call.name == 'pay'),
        )
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final manager =
              context.getBean<ToolCallingManager>()
                  as DefaultToolCallingManager;
          expect(manager.maxCallsPerToolDefault, 3);
          expect(manager.excludedTools, {'search'});
          expect(manager.maxTotalToolCalls, isNull);
          expect(
            manager.onLimitExceeded,
            ToolCallLimitBehavior.returnErrorResponse,
          );
          final policy = manager.confirmationPolicy;
          expect(
            policy.requiresConfirmation(_call('deleteFile'), null),
            isTrue,
          );
          expect(policy.requiresConfirmation(_call('pay'), null), isTrue);
          expect(
            policy.requiresConfirmation(
              _call('book'),
              const ToolMetadata(requiresConfirmation: true),
            ),
            isTrue,
          );
          expect(policy.requiresConfirmation(_call('find'), null), isFalse);
          expect(
            context.getBean<ToolCallingAdvisor>().manager,
            same(manager),
          );
        });
  });

  test('confirmation off: only the names and the beans', () async {
    await runner
        .withPropertyValues(['spring.ai.tools.confirmation.enabled=false'])
        .runAsync((context) async {
          final manager =
              context.getBean<ToolCallingManager>()
                  as DefaultToolCallingManager;
          expect(
            manager.confirmationPolicy.requiresConfirmation(
              _call('book'),
              const ToolMetadata(requiresConfirmation: true),
            ),
            isFalse,
          );
        });
  });

  test('a client without its own tool loop', () async {
    await runner
        .withPropertyValues([
          'spring.ai.chat.client.tool-calling.enabled=false',
        ])
        .runAsync((context) async {
          final model = context.getBean<ChatModel>() as MockChatModel
            ..respondToolCalls([_call('find')]);
          final response = await context
              .getBean<ChatClientBuilder>()
              .build()
              .prompt('x')
              .call()
              .chatResponse();
          expect(response!.hasToolCalls, isTrue);
          expect(model.prompts, hasLength(1));
        });
  });
}
