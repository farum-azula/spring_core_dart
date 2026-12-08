import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

ChatResponse _delta(
  List<MessagePart> parts, {
  ChatGenerationMetadata metadata = ChatGenerationMetadata.empty,
  ChatResponseMetadata response = ChatResponseMetadata.empty,
}) => ChatResponse([
  Generation(AssistantMessage(parts), metadata: metadata),
], metadata: response);

void main() {
  test('text and reasoning deltas join; a payload closes reasoning', () async {
    final whole = await MessageAggregator.aggregate(
      Stream.fromIterable([
        _delta([const ReasoningPart('Let me ')]),
        _delta([const ReasoningPart('think')]),
        _delta([
          const ReasoningPart('', payload: OpaquePayload('anthropic', 'sig')),
        ]),
        _delta([const ReasoningPart('', payload: OpaquePayload('a', 'red'))]),
        _delta([const TextPart('Du')]),
        _delta([const TextPart('ne')]),
      ]),
    );
    final parts = whole.result!.output.parts;
    expect(parts, hasLength(3));
    expect((parts[0] as ReasoningPart).text, 'Let me think');
    expect((parts[0] as ReasoningPart).payload!.value, 'sig');
    expect((parts[1] as ReasoningPart).payload!.value, 'red');
    expect(whole.text, 'Dune');
    expect(whole.result!.output.reasoning, 'Let me think');
  });

  test('tool call pieces join by index, a whole call replaces them', () async {
    final whole = await MessageAggregator.aggregate(
      Stream.fromIterable([
        _delta([
          const ToolCallPart(
            id: 'c1',
            name: 'findBooks',
            arguments: '',
            partial: true,
            index: 1,
          ),
        ]),
        _delta([
          const ToolCallPart(
            id: '',
            name: '',
            arguments: '{"q":',
            partial: true,
            index: 1,
          ),
        ]),
        _delta([
          const ToolCallPart(
            id: '',
            name: '',
            arguments: '"dune"}',
            partial: true,
            index: 1,
          ),
        ]),
      ]),
    );
    final call = whole.result!.output.toolCalls.single;
    expect(call.id, 'c1');
    expect(call.name, 'findBooks');
    expect(call.arguments, '{"q":"dune"}');
    expect(call.partial, isFalse, reason: 'every call is whole at the end');

    final replaced = await MessageAggregator.aggregate(
      Stream.fromIterable([
        _delta([
          const ToolCallPart(
            id: 'c',
            name: 'f',
            arguments: '{"a',
            partial: true,
          ),
        ]),
        _delta([const ToolCallPart(id: 'c', name: 'f', arguments: '{"a":1}')]),
      ]),
    );
    expect(replaced.result!.output.toolCalls.single.arguments, '{"a":1}');
  });

  test('the last reason wins; usage is the largest count; first id', () async {
    final whole = await MessageAggregator.aggregate(
      Stream.fromIterable([
        _delta(
          [const TextPart('a')],
          response: const ChatResponseMetadata(
            id: 'msg_1',
            model: 'm',
            usage: Usage(promptTokens: 10),
          ),
        ),
        _delta(
          [],
          metadata: const ChatGenerationMetadata(
            finishReason: 'end_turn',
            category: FinishReasonCategory.completed,
          ),
          response: const ChatResponseMetadata(
            id: 'other',
            usage: Usage(promptTokens: 10, completionTokens: 7),
          ),
        ),
      ]),
    );
    expect(whole.metadata.id, 'msg_1');
    expect(whole.metadata.model, 'm');
    expect(whole.metadata.usage.totalTokens, 17);
    expect(whole.result!.metadata.finishReason, 'end_turn');
    expect(
      whole.hasFinishReasonCategory(FinishReasonCategory.completed),
      isTrue,
    );
  });

  test('aggregating passes the stream through and reports the whole', () async {
    ChatResponse? reported;
    final seen = await MessageAggregator.aggregating(
      Stream.fromIterable([
        _delta([const TextPart('x')]),
        _delta([const TextPart('y')]),
      ]),
      (whole) => reported = whole,
    ).map((r) => r.text).toList();
    expect(seen, ['x', 'y']);
    expect(reported!.text, 'xy');
  });
}
