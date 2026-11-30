// The examples of the generative UI instructions are replies the app
// takes: each, given as the model's reply in A2UI Express (the format of
// the app's small window), makes its surfaces with no error; the one of
// three books makes three BookCard surfaces, each its own surfaceId.
import 'package:ai_chat/spring_gen/main.spring.dart';
import 'package:ai_chat/src/generative_ui/generative_ui_instructions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

/// Each example of the instructions: the user's question and the reply.
final _examples = {
  for (final match in RegExp(
    r'^The user writes: (.+)\nYou answer:\n([\s\S]+?</a2ui>)',
    multiLine: true,
  ).allMatches(generativeUiInstructions))
    match[1]!: match[2]!,
};

void main() {
  final app = springBootTest(springApplication);

  test('the instructions have an example of several books', () {
    expect(_examples, hasLength(5));
    expect(
      _examples['Recommend three books for a rainy evening.'],
      contains('surface("book-rainy-3")'),
    );
    expect(generativeUiInstructions, contains("the user's language"));
  });

  for (final MapEntry(key: question, value: reply) in _examples.entries) {
    testWidgets('"$question": the reply makes its surfaces, no error', (
      tester,
    ) async {
      final catalog = app.getBean<A2uiCatalog>();
      final model = MockChatModel()..respondStream([reply]);
      final conversation = A2uiConversation(
        ChatClient.create(model),
        catalog,
        instructions: generativeUiInstructions,
        components: {for (final c in catalog.components) catalog.nameOf(c)},
        capabilities: const ModelCapabilities(contextWindow: 8192),
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send(question));

      final kinds = [for (final entry in conversation.entries) entry.kind];
      expect(kinds, isNot(contains(A2uiEntryKind.error)), reason: '$kinds');
      expect(kinds, isNot(contains(A2uiEntryKind.failure)), reason: '$kinds');
      final surfaces = [
        for (final entry in conversation.entries) ?entry.surface,
      ];
      expect(surfaces, hasLength('surface("'.allMatches(reply).length));
      for (final surface in surfaces) {
        expect(catalog.validate(surface), isEmpty);
      }
      if (question.startsWith('Recommend three books')) {
        expect(
          [for (final s in surfaces) s.componentsModel.get('root')?.type],
          ['BookCard', 'BookCard', 'BookCard'],
        );
      }
    });
  }
}
