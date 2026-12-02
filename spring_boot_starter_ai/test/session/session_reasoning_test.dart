// What a session's compaction and window do to a model's reasoning bound
// to the history before it (Anthropic's thinking blocks, whose signature
// the API checks against everything before the block: a block replayed
// after the history before it changed is refused with a 400). A message
// the newest compaction carried over, or one kept by a window that cut
// older events, goes into the prompt marked historyChanged, and the
// Anthropic request leaves its thinking out; the messages written after
// the compaction keep theirs; the log keeps every message as it was.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_mapping.dart'
    show anthropicProvider, anthropicRequest;
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

// An answer with Anthropic's thinking (its signature) before its text.
ChatResponse _thought(String text) => ChatResponse([
  Generation(
    AssistantMessage([
      ReasoningPart(
        '',
        payload: OpaquePayload(anthropicProvider, {'signature': 'sig-$text'}),
      ),
      TextPart(text),
    ]),
  ),
]);

// The blocks' types of each assistant turn of the Anthropic request of
// [messages].
List<List<String>> _assistantBlocks(List<Message> messages) => [
  for (final turn in anthropicRequest(
    'claude-fable-5-2',
    messages,
    const AnthropicChatOptions(),
  ).messages)
    if (turn.role == 'assistant')
      [for (final block in turn.content) block.type],
];

List<bool> _marks(Prompt prompt) => [
  for (final message in prompt.messages)
    if (message case final AssistantMessage assistant) assistant.historyChanged,
];

Future<void> _turn(ChatClient chat, String text) => chat
    .prompt(text)
    .advisors([], params: SessionAdvisors.session('s'))
    .call()
    .content();

void main() {
  test('a compaction: the carried-over answers lose their thinking, the '
      'answers after it keep theirs; the log is unchanged', () async {
    final service = DefaultSessionService(InMemorySessionRepository());
    final model = MockChatModel();
    for (final answer in ['Dune', 'Solaris', 'Ubik', 'Emma', 'Kim']) {
      model.respondWith(_thought(answer));
    }
    final chat = ChatClient.builder(
      model,
    ).defaultAdvisors(SessionAdvisors.of(service)).build();
    for (final question in ['A sand book?', 'A sea book?', 'A time book?']) {
      await _turn(chat, question);
    }
    // Before any compaction: nothing changed, the thinking goes back.
    expect(_marks(model.lastPrompt), [false, false]);
    expect(_assistantBlocks(model.lastPrompt.messages), [
      ['thinking', 'text'],
      ['thinking', 'text'],
    ]);

    final result = await service.compact(
      's',
      TurnCountTrigger(1),
      WindowCompactionStrategy(window: const CompactionWindow.lastTurns(2)),
    );
    expect(result.coveredEventCount, 2);
    final view = await service.getEvents('s', EventFilter.active());
    expect([for (final e in view) e.isCarriedOver], everyElement(isTrue));

    await _turn(chat, 'A novel?');
    // The two turns the compaction kept: their history changed.
    expect(_marks(model.lastPrompt), [true, true]);
    expect(_assistantBlocks(model.lastPrompt.messages), [
      ['text'],
      ['text'],
    ]);

    await _turn(chat, 'Another?');
    // The answer written after the compaction keeps its thinking: the
    // oldest blocks are left out, never one between two kept.
    expect(_marks(model.lastPrompt), [true, true, false]);
    expect(_assistantBlocks(model.lastPrompt.messages), [
      ['text'],
      ['text'],
      ['thinking', 'text'],
    ]);

    // The log keeps every message as the model wrote it.
    final log = await service.getEvents('s');
    expect(log.where((e) => e.isCarriedOver), isEmpty);
    final answers = (await service.getMessages(
      's',
    )).whereType<AssistantMessage>();
    expect(answers.map((m) => m.historyChanged), everyElement(isFalse));
    expect(
      answers.map((m) => m.parts.whereType<ReasoningPart>().length),
      everyElement(1),
    );
  });

  test('a window that cut older events marks every answer it keeps; one '
      'that cut nothing marks none', () async {
    final service = DefaultSessionService(InMemorySessionRepository());
    final model = MockChatModel();
    for (final answer in ['Dune', 'Solaris', 'Ubik', 'Emma']) {
      model.respondWith(_thought(answer));
    }
    final chat = ChatClient.builder(model).defaultAdvisors([
      SessionTurnAdvisor(service),
      SessionMemoryAdvisor(service, eventFilter: EventFilter.lastN(4)),
    ]).build();
    await _turn(chat, 'A sand book?');
    await _turn(chat, 'A sea book?');
    // Two events in the log, four kept: nothing cut.
    expect(_marks(model.lastPrompt), [false]);
    expect(_assistantBlocks(model.lastPrompt.messages), [
      ['thinking', 'text'],
    ]);

    await _turn(chat, 'A time book?');
    await _turn(chat, 'A novel?');
    // Six events in the log, the last four kept: cut.
    expect(_marks(model.lastPrompt), [true, true]);
    expect(_assistantBlocks(model.lastPrompt.messages), [
      ['text'],
      ['text'],
    ]);
  });

  test('a provider that binds no reasoning to the history sends it as it '
      'is; the mark changes nothing else', () {
    final message = AssistantMessage(
      [
        const ReasoningPart('thought'),
        const TextPart('Dune'),
      ],
      metadata: const {'source': 'test'},
    );
    final marked = message.withHistoryChanged();
    expect(marked.historyChanged, isTrue);
    expect(identical(marked.withHistoryChanged(), marked), isTrue);
    expect(marked.parts, message.parts);
    expect(marked.metadata, {
      'source': 'test',
      AssistantMessage.historyChangedKey: true,
    });
    expect(message.historyChanged, isFalse);
  });
}
