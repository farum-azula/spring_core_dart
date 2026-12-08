// A tool call cut mid-way, as a stream stopped at the token limit leaves
// it: the loop runs no call of a generation that stopped for length, and
// a cut call's arguments sent back in a later request are read as an
// empty object instead of failing the request (Anthropic, Ollama, Google
// GenAI, which send the arguments as an object).
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_mapping.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_mapping.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_mapping.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

const _cut = ToolCallPart(id: 't1', name: 'findBooks', arguments: '{"q": "du');

ChatResponse _cutAnswer() => ChatResponse([
  Generation(
    AssistantMessage([const TextPart('Looking'), _cut]),
    metadata: const ChatGenerationMetadata(
      finishReason: 'max_tokens',
      category: FinishReasonCategory.truncated,
    ),
  ),
]);

List<ChatResponse> _cutChunks() => [
  ChatResponse([Generation(AssistantMessage.text('Looking'))]),
  ChatResponse([
    Generation(
      AssistantMessage([
        const ToolCallPart(
          id: 't1',
          name: 'findBooks',
          arguments: '{"q": "du',
          partial: true,
          index: 0,
        ),
      ]),
    ),
  ]),
  ChatResponse([
    Generation(
      AssistantMessage(const []),
      metadata: const ChatGenerationMetadata(
        finishReason: 'max_tokens',
        category: FinishReasonCategory.truncated,
      ),
    ),
  ]),
];

void main() {
  var ran = 0;
  final find = FunctionToolCallback<Map<String, Object?>, String>(
    name: 'findBooks',
    description: 'Finds books',
    inputSchema: const {'type': 'object'},
    function: (input, context) {
      ran++;
      return 'Dune';
    },
  );
  setUp(() => ran = 0);

  test('the loop runs no call of an answer cut at the token limit: the '
      'answer is the cut one', () async {
    final model = MockChatModel()..respondWith(_cutAnswer());
    final response = await ChatClient.create(
      model,
    ).prompt('A book?').tools([find]).call().chatResponse();
    expect(ran, 0);
    expect(model.prompts, hasLength(1));
    expect(
      response!.result!.metadata.category,
      FinishReasonCategory.truncated,
    );
  });

  test('nor of a streamed one', () async {
    final model = MockChatModel()..respondBy((_) => _cutAnswer());
    final chunks = await ChatClient.create(
      model,
    ).prompt('A book?').tools([find]).stream().chatResponse().toList();
    expect(ran, 0);
    expect(model.prompts, hasLength(1));
    expect(chunks, isNotEmpty);
    final aggregated = await MessageAggregator.aggregate(
      Stream.fromIterable(_cutChunks()),
    );
    expect(
      const DefaultToolExecutionEligibilityChecker().isToolCallResponse(
        aggregated,
      ),
      isFalse,
    );
  });

  test('the manager refuses to run the calls of a cut answer', () async {
    await expectLater(
      const DefaultToolCallingManager().executeToolCalls(
        Prompt([
          UserMessage('A book?'),
        ], options: ChatOptions(toolCallbacks: [find])),
        _cutAnswer(),
      ),
      throwsStateError,
    );
    expect(ran, 0);
  });

  test("a cut call's arguments in a later request are an empty object", () {
    final cut = AssistantMessage([_cut]);
    final history = [
      UserMessage('A book?'),
      cut,
      ToolResponseMessage([
        const ToolResultPart(id: 't1', name: 'findBooks', result: 'cut'),
      ]),
    ];
    final anthropic = anthropicRequest(
      'claude-sonnet-5-5',
      history,
      const AnthropicChatOptions(),
    );
    final use = anthropic.messages[1].content.single;
    expect(use.type, 'tool_use');
    expect(use.input, isEmpty);
    expect(
      ollamaMessages(history)[1].toolCalls!.single.function.arguments,
      isEmpty,
    );
    final step = googleGenAiInput(history).firstWhere(
      (step) => step.type == 'function_call',
    );
    expect(step.arguments, isEmpty);
    final notAnObject = AssistantMessage([
      const ToolCallPart(id: 't2', name: 'findBooks', arguments: '[1, 2]'),
    ]);
    expect(
      anthropicRequest('claude-sonnet-5-5', [
        UserMessage('x'),
        notAnObject,
      ], const AnthropicChatOptions()).messages[1].content.single.input,
      isEmpty,
    );
  });
}
