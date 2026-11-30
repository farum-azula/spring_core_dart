// The tool loop of a ChatClient (ToolCallingAdvisor and
// DefaultToolCallingManager): calls run and their results sent back, the
// usage added up, failures, limits, returnDirect, confirmation, streaming.
import 'dart:async';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

FunctionToolCallback<Map<String, Object?>, Object?> _tool(
  String name,
  FutureOr<Object?> Function(Map<String, Object?> input, ToolContext? context)
  run, {
  ToolMetadata metadata = const ToolMetadata(),
}) => FunctionToolCallback<Map<String, Object?>, Object?>(
  name: name,
  description: 'The $name tool',
  inputSchema: const {'type': 'object'},
  metadata: metadata,
  function: run,
);

ToolCallPart _call(String name, {String id = 'c1', String arguments = '{}'}) =>
    ToolCallPart(id: id, name: name, arguments: arguments);

void main() {
  late MockChatModel model;

  setUp(() => model = MockChatModel());

  test('a call runs, its result goes back, the model answers', () async {
    String? tenant;
    final find = _tool('findBooks', (input, context) {
      tenant = context!.values['tenant'] as String?;
      return [
        {'title': 'Dune', 'q': input['q']},
      ];
    });
    model
      ..respondWith(
        ChatResponse(
          [
            Generation(
              AssistantMessage([_call('findBooks', arguments: '{"q":"dune"}')]),
              metadata: const ChatGenerationMetadata(
                category: FinishReasonCategory.toolCall,
              ),
            ),
          ],
          metadata: const ChatResponseMetadata(
            usage: Usage(promptTokens: 10, completionTokens: 2),
          ),
        ),
      )
      ..respond(
        'Dune is in.',
        usage: const Usage(promptTokens: 20, completionTokens: 5),
      );

    final response = await ChatClient.create(model)
        .prompt('Is Dune in?')
        .tools([find])
        .toolContext({'tenant': 'neon'})
        .call()
        .chatResponse();

    expect(response!.text, 'Dune is in.');
    expect(response.metadata.usage.totalTokens, 37);
    expect(tenant, 'neon');
    expect(model.prompts, hasLength(2));
    final second = model.prompts.last.messages;
    expect(second[1], isA<AssistantMessage>());
    final result = (second.last as ToolResponseMessage).responses.single;
    expect(result.id, 'c1');
    expect(result.result, '[{"title":"Dune","q":"dune"}]');
    expect(result.isError, isFalse);
  });

  test(
    'a tool that throws an Exception tells the model; an Error fails',
    () async {
      model
        ..respondToolCalls([_call('broken')])
        ..respond('Sorry.');
      final failing = _tool(
        'broken',
        (_, _) => throw const FormatException('bad isbn'),
      );
      expect(
        await ChatClient.create(model)
            .prompt('x')
            .tools([failing])
            .call()
            .content(),
        'Sorry.',
      );
      final result = (model.lastPrompt.messages.last as ToolResponseMessage)
          .responses
          .single;
      // Text for the model, not marked as an error (Spring AI's
      // ToolResponse has no such flag); its message without its type.
      expect(result.isError, isFalse);
      expect(result.result, contains('bad isbn'));
      expect(result.result, isNot(startsWith('Exception: ')));

      model
        ..reset()
        ..respondToolCalls([_call('bug')]);
      await expectLater(
        ChatClient.create(model)
            .prompt('x')
            .tools([_tool('bug', (_, _) => throw StateError('a bug'))])
            .call()
            .content(),
        throwsA(isA<ToolExecutionException>()),
      );
    },
  );

  test(
    'a limit reached ends the loop, or tells the model when asked',
    () async {
      model.respondToolCalls([
        _call('ping'),
      ]); // repeats: the model keeps calling
      final ping = _tool('ping', (_, _) => 'pong');
      final client = ChatClient.builder(model)
          .toolCallingAdvisor(
            const ToolCallingAdvisor(
              manager: DefaultToolCallingManager(maxCallsPerToolDefault: 2),
            ),
          )
          .build();
      final response = await client
          .prompt('x')
          .tools([ping])
          .call()
          .chatResponse();
      expect(
        response!.result!.metadata.finishReason,
        ToolCallLimitExceededException.finishReason,
      );
      expect(model.prompts, hasLength(3));

      model
        ..reset()
        ..respondToolCalls([_call('ping'), _call('ping', id: 'c2')])
        ..respond('done');
      final told = ChatClient.builder(model)
          .toolCallingAdvisor(
            const ToolCallingAdvisor(
              manager: DefaultToolCallingManager(
                maxCallsPerToolDefault: 1,
                onLimitExceeded: ToolCallLimitBehavior.returnErrorResponse,
              ),
            ),
          )
          .build();
      expect(await told.prompt('x').tools([ping]).call().content(), 'done');
      final results =
          (model.lastPrompt.messages.last as ToolResponseMessage).responses;
      expect(results.first.isError, isFalse);
      expect(results.last.isError, isFalse);
      expect(results.last.result, contains('limit'));
    },
  );

  test(
    'return-error-response has a ceiling: a model that goes over a limit '
    'it was told of ends the loop',
    () async {
      var ran = 0;
      final ping = _tool('ping', (_, _) {
        ran++;
        return 'pong';
      });
      ChatClient client(DefaultToolCallingManager manager) =>
          ChatClient.builder(model)
              .toolCallingAdvisor(ToolCallingAdvisor(manager: manager))
              .build();

      // A model that keeps calling, a turn of the event loop each round
      // (so a loop without a ceiling ends with a TimeoutException).
      var rounds = 0;
      void callForever(List<String> tools) => model.respondBy((prompt) async {
        await Future<void>.delayed(Duration.zero);
        return ChatResponse([
          Generation(
            AssistantMessage([_call(tools[rounds++ % tools.length])]),
            metadata: const ChatGenerationMetadata(
              category: FinishReasonCategory.toolCall,
            ),
          ),
        ]);
      });

      // A tool's own limit: told once, then the loop ends.
      callForever(['ping']);
      final perTool =
          await client(
                const DefaultToolCallingManager(
                  maxCallsPerToolDefault: 2,
                  onLimitExceeded: ToolCallLimitBehavior.returnErrorResponse,
                ),
              )
              .prompt('x')
              .tools([ping])
              .call()
              .chatResponse()
              .timeout(
                const Duration(seconds: 5),
              );
      expect(
        perTool!.result!.metadata.finishReason,
        ToolCallLimitExceededException.finishReason,
      );
      expect(ran, 2);
      expect(model.prompts, hasLength(4));
      final told = (model.prompts.last.messages.last as ToolResponseMessage)
          .responses
          .single;
      expect(told.result, contains('limit (2) exceeded'));

      // The total: calls of other tools over it end the loop too.
      ran = 0;
      var other = 0;
      final pong = _tool('pong', (_, _) => other++);
      model.reset();
      callForever(['ping', 'pong']);
      final total =
          await client(
                const DefaultToolCallingManager(
                  maxCallsPerToolDefault: null,
                  maxTotalToolCalls: 3,
                  onLimitExceeded: ToolCallLimitBehavior.returnErrorResponse,
                ),
              )
              .prompt('x')
              .tools([ping, pong])
              .call()
              .chatResponse()
              .timeout(
                const Duration(seconds: 5),
              );
      expect(
        total!.result!.metadata.finishReason,
        ToolCallLimitExceededException.finishReason,
      );
      expect(ran + other, 3);
      expect(model.prompts, hasLength(5));
    },
  );

  test(
    'returnDirect: the results are the answer, the model is asked once',
    () async {
      model.respondToolCalls([_call('isbn')]);
      final isbn = _tool(
        'isbn',
        (_, _) => '978-0',
        metadata: const ToolMetadata(returnDirect: true),
      );
      expect(
        await ChatClient.create(model)
            .prompt('x')
            .tools([isbn])
            .call()
            .content(),
        '"978-0"',
      );
      expect(model.prompts, hasLength(1));
    },
  );

  test(
    'a call that needs confirmation pauses the loop; the decisions run it '
    'through the manager, and the conversation goes on with the results',
    () async {
      var ran = 0;
      final delete = _tool(
        'deleteBook',
        (_, _) => ran++,
        metadata: const ToolMetadata(requiresConfirmation: true),
      );
      final find = _tool('findBook', (_, _) => 'Dune');
      model.respondToolCalls([
        _call('findBook', id: 'find-1'),
        _call('deleteBook', id: 'del-1'),
      ]);
      final chat = ChatClient.create(model);
      final reply = await chat
          .prompt('Delete Dune')
          .tools([find, delete])
          .call()
          .chatResponse();
      expect(ToolCallDecisions.awaitingDecision(reply), ['del-1']);
      expect(ToolCallDecisions.isAwaitingDecision(reply), isTrue);
      expect(ran, 0);

      const manager = DefaultToolCallingManager();
      final prompt = Prompt(
        [UserMessage('Delete Dune')],
        options: ChatOptions(toolCallbacks: [find, delete]),
      );
      expect(
        () => manager.executeToolCalls(
          prompt,
          reply!,
          ToolCallDecisions([ToolCallDecision.allow('del-1')]),
        ),
        throwsArgumentError,
      );
      final denied = await manager.executeToolCalls(
        prompt,
        reply!,
        ToolCallDecisions([
          ToolCallDecision.allow('find-1'),
          ToolCallDecision.deny('del-1'),
        ]),
      );
      expect(ran, 0);
      expect(
        (denied.conversationHistory.last as ToolResponseMessage).responses.map(
          (r) => r.result,
        ),
        ['"Dune"', ToolCallDecision.defaultDenyMessage],
      );
      final allowed = await manager.executeToolCalls(
        prompt,
        reply,
        ToolCallDecisions([
          ToolCallDecision.allow('find-1'),
          ToolCallDecision.allow('del-1'),
        ]),
      );
      expect(ran, 1);

      model
        ..reset()
        ..respond('Deleted.');
      expect(
        await chat
            .prompt()
            .messages(allowed.conversationHistory)
            .tools([find, delete])
            .call()
            .content(),
        'Deleted.',
      );
      expect(
        ToolCallConfirmationPolicy.forTools([
              'findBook',
            ])
            .or(ToolCallConfirmationPolicy.none)
            .requiresConfirmation(
              _call('findBook', id: 'x'),
              null,
            ),
        isTrue,
      );
    },
  );

  test('calls without their own ids are decided by position', () {
    final keys = ToolCallDecisions.toolCallKeys(
      AssistantMessage([
        _call('a', id: 'same'),
        _call('b', id: 'same'),
        _call('c', id: 'own'),
      ]),
    );
    expect(keys, ['#0', '#1', 'own']);
  });

  test(
    'streamed: only the text reaches the caller, the loop runs between',
    () async {
      model
        ..respondWith(
          ChatResponse([
            Generation(
              AssistantMessage([_call('findBooks')]),
              metadata: const ChatGenerationMetadata(
                category: FinishReasonCategory.toolCall,
              ),
            ),
          ]),
        )
        ..respondStream(['Du', 'ne']);
      final pieces = await ChatClient.create(model)
          .prompt('x')
          .tools([_tool('findBooks', (_, _) => '[]')])
          .stream()
          .content()
          .toList();
      expect(pieces, ['Du', 'ne']);
      expect(model.prompts, hasLength(2));
    },
  );

  test('without the loop the calls come back unrun', () async {
    model.respondToolCalls([_call('findBooks')]);
    var ran = false;
    final response = await ChatClient.builder(model)
        .toolCallingAdvisor(null)
        .build()
        .prompt('x')
        .tools([_tool('findBooks', (_, _) => ran = true)])
        .call()
        .chatResponse();
    expect(response!.hasToolCalls, isTrue);
    expect(ran, isFalse);
  });

  test('a tool the request does not have is an error', () async {
    model.respondToolCalls([_call('secret')]);
    await expectLater(
      ChatClient.create(model).prompt('x').call().content(),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          'No ToolCallback found for tool name: secret',
        ),
      ),
    );
  });

  test("the exception processor as Spring AI's: the message without its "
      'type, a fallback for none, rethrowIf thrown as it is', () {
    const definition = ToolDefinition(
      name: 'stock',
      description: 'd',
      inputSchema: {'type': 'object'},
    );
    const processor = DefaultToolExecutionExceptionProcessor();
    expect(
      processor.process(
        ToolExecutionException(definition, Exception('no stock')),
      ),
      'no stock',
    );
    expect(
      processor.process(ToolExecutionException(definition, Exception())),
      startsWith('Exception occurred in tool: stock ('),
    );
    final picky = DefaultToolExecutionExceptionProcessor(
      rethrowIf: (error) => error is FormatException,
    );
    expect(
      () => picky.process(
        const ToolExecutionException(definition, FormatException('x')),
      ),
      throwsFormatException,
    );
  });

  test('a result: null as null, "Done" only for a tool of no value', () async {
    final none = FunctionToolCallback<Map<String, Object?>, String?>(
      name: 'none',
      description: 'd',
      function: (_, _) => null,
      inputSchema: const {'type': 'object'},
    );
    final nothing = FunctionToolCallback<Map<String, Object?>, void>(
      name: 'nothing',
      description: 'd',
      function: (_, _) {},
      inputSchema: const {'type': 'object'},
    );
    expect(await none.call('{}'), 'null');
    expect(await nothing.call('{}'), '"Done"');
  });
}
