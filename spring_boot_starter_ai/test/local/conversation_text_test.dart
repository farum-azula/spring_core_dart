// ConversationText: a prompt written for an engine that takes one text
// and the instructions apart: one user message as it was; earlier turns in
// order, the model's answers and the tools' results after their lines;
// the system text apart; lines of the application's own. A LocalChatModel
// bean over such an engine gets the whole conversation a ChatClient sends
// and keeps the ChatModel contract; one that hands its engine the last
// user message alone breaks it.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

/// An engine that takes one text and the instructions apart (as an
/// operating system's model called once per answer), answering with what
/// it was given.
final class _OneTextEngine {
  final received = <({String? instructions, String prompt})>[];

  Future<String> generateText({
    required String prompt,
    String? instructions,
  }) async {
    received.add((instructions: instructions, prompt: prompt));
    return [?instructions, prompt].join('\n');
  }
}

/// The adapter as the README writes it: the conversation as one text.
final class _OneTextChatModel extends LocalChatModel {
  _OneTextChatModel(this.engine) : super(readiness: const ModelAvailable());

  final _OneTextEngine engine;

  @override
  ModelCapabilities get capabilities => const ModelCapabilities();

  @override
  Future<void> prepare([ProgressSink? progress]) async {}

  @override
  Stream<ChatResponse> generate(Prompt prompt) async* {
    const conversation = ConversationText();
    final answer = await engine.generateText(
      prompt: conversation.textOf(prompt),
      instructions: conversation.instructionsOf(prompt),
    );
    yield ChatResponse([Generation(AssistantMessage.text(answer))]);
  }
}

/// The adapter that loses the conversation: the last user message alone.
final class _LastMessageChatModel extends _OneTextChatModel {
  _LastMessageChatModel(super.engine);

  @override
  Stream<ChatResponse> generate(Prompt prompt) async* {
    final answer = await engine.generateText(
      prompt: prompt.userMessage?.text ?? '',
    );
    yield ChatResponse([Generation(AssistantMessage.text(answer))]);
  }
}

final _engine = _OneTextEngine();

final _application = SpringApplication(
  [
    BeanModule('application', [
      BeanDefinition<_OneTextChatModel>(
        name: 'oneTextChatModel',
        types: const [_OneTextChatModel, LocalChatModel, ChatModel],
        create: (_) => _OneTextChatModel(_engine),
      ),
    ]),
  ],
  autoConfigurations: [
    springBootAutoConfiguration,
    springBootStarterAiAutoConfiguration,
  ],
);

void main() {
  const conversation = ConversationText();

  test('one user message is its text, as it was', () {
    expect(
      conversation.textOf(Prompt.text('Write a short poem about the sea.')),
      'Write a short poem about the sea.',
    );
  });

  test('the system text goes apart: the system messages joined, null for '
      'none', () {
    final prompt = Prompt([
      SystemMessage('You are a poet.'),
      SystemMessage('Answer briefly.'),
      UserMessage('Write a short poem about the sea.'),
    ]);
    expect(
      conversation.instructionsOf(prompt),
      'You are a poet.\n\nAnswer briefly.',
    );
    expect(conversation.textOf(prompt), 'Write a short poem about the sea.');
    expect(conversation.instructionsOf(Prompt.text('Hi')), isNull);
  });

  test("earlier turns in order, the model's answers after their line: a "
      'retry sees its broken answer and the error', () {
    final prompt = Prompt([
      SystemMessage('Answer with A2UI.'),
      UserMessage('Show a card of the note.'),
      AssistantMessage.text('<a2ui>card(title=</a2ui>'),
      UserMessage('PARSE_ERROR at line 1, column 18'),
    ]);
    expect(conversation.instructionsOf(prompt), 'Answer with A2UI.');
    expect(
      conversation.textOf(prompt),
      'Show a card of the note.\n'
      '\n'
      'Your previous answer:\n'
      '<a2ui>card(title=</a2ui>\n'
      '\n'
      'PARSE_ERROR at line 1, column 18',
    );
  });

  test("the tools' results after their line, a model's tool calls alone "
      'left out; lines of your own', () {
    final prompt = Prompt([
      UserMessage('Is the order paid?'),
      AssistantMessage([
        const ToolCallPart(id: 'c1', name: 'order', arguments: '{"id":7}'),
      ]),
      ToolResponseMessage([
        const ToolResultPart(id: 'c1', name: 'order', result: '{"paid":true}'),
      ]),
      AssistantMessage.text('It is paid.'),
      UserMessage('Thanks.'),
    ]);
    expect(
      conversation.textOf(prompt),
      'Is the order paid?\n'
      '\n'
      'The tools answered:\n'
      'order: {"paid":true}\n'
      '\n'
      'Your previous answer:\n'
      'It is paid.\n'
      '\n'
      'Thanks.',
    );
    const own = ConversationText(
      previousAnswer: 'Model:',
      toolResults: 'Tools:',
      separator: '\n',
    );
    expect(
      own.textOf(prompt),
      'Is the order paid?\n'
      'Tools:\n'
      'order: {"paid":true}\n'
      'Model:\n'
      'It is paid.\n'
      'Thanks.',
    );
  });

  test(
    'the ChatModel contract: kept by the adapter that writes the whole '
    'conversation, broken by one that hands the last message alone',
    () async {
      expect(
        await ChatModelContract.violations(_OneTextChatModel(_OneTextEngine())),
        isEmpty,
      );
      final broken = await ChatModelContract.violations(
        _LastMessageChatModel(_OneTextEngine()),
      );
      expect(broken, [
        contains('the earlier turns of a prompt did not reach the model'),
        contains('the system text of a prompt did not reach the model'),
      ]);
    },
  );

  group('a LocalChatModel bean over a one-text engine', () {
    final app = springBootTest(_application);

    setUp(_engine.received.clear);

    test('gets the whole conversation a ChatClient sends: the system text '
        'apart, the history in order', () async {
      final chat = ChatClient.create(app.getBean<ChatModel>());
      await chat
          .prompt()
          .system('Answer briefly.')
          .messages([
            UserMessage('My name is Ann.'),
            AssistantMessage.text('Hello, Ann.'),
          ])
          .user('What is my name?')
          .call()
          .content();
      expect(_engine.received, [
        (
          instructions: 'Answer briefly.',
          prompt:
              'My name is Ann.\n'
              '\n'
              'Your previous answer:\n'
              'Hello, Ann.\n'
              '\n'
              'What is my name?',
        ),
      ]);
    });
  });
}
