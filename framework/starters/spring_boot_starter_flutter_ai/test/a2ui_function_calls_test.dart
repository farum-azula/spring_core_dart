// The function calls of a model's reply: a call nested six deep (A2UI no
// longer limits the nesting to five) is taken; a function of the basic
// catalog, the renderer's alone, is refused when the model asks for it.
// The application's functions the model may call, and a call of the
// renderer's nested in their arguments: a2ui_functions_test.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'support/library.dart';

// `not` applied [depth] times to `true`.
Map<String, Object?> _nested(int depth, [String? catalogId]) {
  Object? value = true;
  for (var i = 0; i < depth; i++) {
    value = {
      '@call': 'not',
      'args': {'value': value},
      'catalogId': ?catalogId,
    };
  }
  return value! as Map<String, Object?>;
}

void main() {
  for (final depth in [5, 6, 20]) {
    testWidgets('a component whose property is $depth function calls deep '
        'is taken: no error, the surface is drawn', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      final model = MockChatModel()
        ..respondStream([
          block('A book.', [
            createSurface(catalog.id, [
              {
                'id': 'root',
                'component': 'BookEdition',
                'format': 'Hardcover',
                'available': _nested(depth, catalog.basic.id),
              },
            ]),
          ]),
        ])
        ..respondStream(['Not asked.']);
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send('A book'));
      await drain(tester, conversation);
      expect(textsOf(conversation, A2uiEntryKind.error), isEmpty);
      expect(surfacesOf(conversation), hasLength(1));
      expect(model.prompts, hasLength(1));
    });
  }

  testWidgets('the same in the compact format: six nested calls of a '
      'property', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final call = [
      for (var i = 0; i < 6; i++) 'not(',
      'true',
      for (var i = 0; i < 6; i++) ', catalogId="${catalog.basic.id}")',
    ].join();
    final model = MockChatModel()
      ..respondStream([
        'A book.\n<a2ui>\nsurface("library")\n'
            'root = BookEdition("Hardcover", $call)\n</a2ui>\n',
      ])
      ..respondStream(['Not asked.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
      format: const A2uiAgentReplyFormat(ExpressFormatFactory()),
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A book'));
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.error), isEmpty);
    expect(surfacesOf(conversation), hasLength(1));
  });

  // The basic catalog's functions are all the renderer's alone: the model
  // may call only the application's functions it allows.
  test('the basic catalog has no function the agent may call', () async {
    final (catalog, _) = await startLibrary();
    for (final implementation in [catalog.basic]) {
      for (final function in implementation.functions.values) {
        expect(
          function.allowedCallers,
          AllowedCallers.rendererOnly,
          reason: function.name,
        );
      }
    }
  });

  for (final (name, nested) in [
    ('a function of the renderer', false),
    ('one nested in the arguments of another', true),
  ]) {
    test(
      "the renderer refuses the model's callRendererFunction of $name",
      () async {
        final (catalog, _) = await startLibrary();
        final basic = catalog.basic.id;
        final sent = <Object?>[];
        final processor = catalog.processor(outbound: sent.add);
        addTearDown(processor.dispose);
        processor.processMessages([
          createSurface(catalog.id, [
            {'id': 'root', 'component': 'BookEdition', 'format': 'Hardcover'},
          ]),
        ]);
        processor.processMessages([
          {
            'version': '1.0',
            'callRendererFunction': {
              'functionCallId': 'c1',
              'callFunction': {
                '@call': 'formatString',
                'catalogId': basic,
                'args': {'value': nested ? _nested(1, basic) : 'x'},
              },
            },
          },
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(
          [
            for (final message in sent)
              (message! as RendererToAgentMessage).toJson(),
          ],
          [
            {
              'version': '1.0',
              'rendererFunctionResponse': {
                'functionCallId': 'c1',
                'error': {
                  'code': 'INVALID_FUNCTION_CALL',
                  'message': contains('rendererOnly'),
                },
              },
            },
          ],
        );
      },
    );
  }
}
