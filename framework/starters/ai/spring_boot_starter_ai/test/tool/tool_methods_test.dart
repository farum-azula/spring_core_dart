// @Tool methods of a bean (test/app/tools_app.dart), as the generator
// lists them and the starter makes their tools: the schema from the
// parameters, the calls with their types, ToolContext, defaults,
// returnDirect and confirmation, given to a ChatClient as the bean itself.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../app/tools_app.dart';
import '../spring_gen/app/tools_app.spring.dart';

ApplicationContextRunner _runner(MockChatModel model) =>
    const ApplicationContextRunner()
        .withUserConfiguration($application)
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withBean<ChatModel>(() => model);

void main() {
  test(
    'the bean is its tools: names, descriptions, schemas, metadata',
    () async {
      await _runner(MockChatModel()).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final tools = ToolCallbacks.from([context.getBean<CatalogTools>()]);
        expect(tools.map((t) => t.definition.name), [
          'findBooks',
          'reserve',
          'deleteBook',
        ]);
        final find = tools.first.definition;
        expect(find.description, 'Finds books by a phrase');
        expect(find.inputSchema['required'], ['phrase']);
        expect((find.inputSchema['properties']! as Map)['phrase'], {
          'type': 'string',
          'minLength': 2,
          'description': 'Words of the title',
        });
        expect((find.inputSchema['properties']! as Map)['limit'], {
          'type': 'integer',
          'minimum': 1,
        });
        final reserve = tools[1];
        expect(
          (reserve.definition.inputSchema['properties']! as Map).keys,
          ['isbn'],
          reason: 'the ToolContext parameter is not in the schema',
        );
        expect(reserve.metadata.returnDirect, isTrue);
        expect(tools.last.metadata.requiresConfirmation, isTrue);
      });
    },
  );

  test(
    'calls read the arguments as their types; defaults and context apply',
    () async {
      await _runner(MockChatModel()).runAsync((context) async {
        final bean = context.getBean<CatalogTools>();
        final tools = ToolCallbacks.from([bean]);
        expect(
          jsonDecode(await tools.first.call('{"phrase":"dune"}')),
          [
            {'isbn': '978-0', 'title': 'Dune'},
          ],
        );
        expect(
          await tools[1].call(
            '{"isbn":"978-0"}',
            const ToolContext({'user': 'ann'}),
          ),
          '"Reserved 978-0 for ann"',
        );
        expect(await tools.last.call('{"isbn":"1"}'), '"Done"');
        // A missing argument is the model's mistake, told to it: an
        // Exception, not an Error that fails the call.
        await expectLater(tools.last.call('{}'), throwsFormatException);
        expect(bean.calls, [
          'findBooks(dune, 5)',
          'reserve(978-0, ann)',
          'delete(1)',
        ]);
      });
    },
  );

  test('a ChatClient runs them: the model calls, the bean answers', () async {
    final model = MockChatModel()
      ..respondToolCalls([
        const ToolCallPart(
          id: 'c1',
          name: 'findBooks',
          arguments: '{"phrase":"space","limit":1}',
        ),
      ])
      ..respond('Try Dune.');
    await _runner(model).runAsync((context) async {
      final chat = context.getBean<ChatClientBuilder>().build();
      final bean = context.getBean<CatalogTools>();
      expect(
        await chat
            .prompt('Something about space')
            .tools([bean])
            .call()
            .content(),
        'Try Dune.',
      );
      expect(bean.calls, ['findBooks(space, 1)']);
      final schemaSent =
          model.prompts.first.options!.toolCallbacks.first.definition;
      expect(schemaSent.name, 'findBooks');
    });
  });
}
