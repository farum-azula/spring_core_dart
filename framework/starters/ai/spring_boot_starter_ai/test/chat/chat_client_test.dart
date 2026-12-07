import 'dart:async';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

/// An advisor that records the order it ran in and adds to the context.
final class _Recording extends BaseAdvisor {
  _Recording(this.name, this.order, this.trail);

  @override
  final String name;

  @override
  final int order;

  final List<String> trail;

  @override
  ChatClientRequest before(ChatClientRequest request, AdvisorChain chain) {
    trail.add('$name in');
    return request.withContext({name: true});
  }

  @override
  ChatClientResponse after(ChatClientResponse response, AdvisorChain chain) {
    trail.add('$name out');
    return response;
  }
}

/// A tool for the tests.
final class _Tool implements ToolCallback {
  _Tool(String name)
    : definition = ToolDefinition(
        name: name,
        description: 'A tool',
        inputSchema: const {'type': 'object'},
      );

  @override
  final ToolDefinition definition;

  @override
  ToolMetadata get metadata => const ToolMetadata();

  @override
  FutureOr<String> call(String arguments, [ToolContext? context]) => 'ok';
}

void main() {
  late MockChatModel model;

  setUp(() => model = MockChatModel()..respond('Dune'));

  test('system and user text, params filling their placeholders', () async {
    final chat = ChatClient.builder(model)
        .defaultSystem('You recommend {kind}.', params: {'kind': 'books'})
        .build();
    final answer = await chat
        .prompt()
        .user('Something for a {mood} evening', params: {'mood': 'rainy'})
        .call()
        .content();
    expect(answer, 'Dune');
    final prompt = model.lastPrompt;
    expect(prompt.systemMessage!.text, 'You recommend books.');
    expect(prompt.userMessage!.text, 'Something for a rainy evening');
  });

  test('text without params is sent as it is, braces and all', () async {
    await ChatClient.create(model)
        .prompt('Write {"a": 1} as YAML')
        .call()
        .content();
    expect(model.lastPrompt.userMessage!.text, 'Write {"a": 1} as YAML');
  });

  test('a request replaces the default system and user text', () async {
    final chat = ChatClient.builder(model)
        .defaultSystem('Default system')
        .defaultUser('Default user')
        .build();
    await chat.prompt().call().content();
    expect(model.lastPrompt.userMessage!.text, 'Default user');
    await chat.prompt().system('Own system').user('Own user').call().content();
    expect(model.lastPrompt.systemMessage!.text, 'Own system');
    expect(model.lastPrompt.userMessage!.text, 'Own user');
  });

  test(
    'messages go between the system and the user text; media follows',
    () async {
      final cover = Media.png([1, 2, 3]);
      await ChatClient.builder(model)
          .defaultSystem('S')
          .build()
          .prompt()
          .messages([UserMessage('earlier'), AssistantMessage.text('reply')])
          .user('What is on it?', media: [cover])
          .call()
          .content();
      final messages = model.lastPrompt.messages;
      expect(messages.map((m) => m.messageType), [
        MessageType.system,
        MessageType.user,
        MessageType.assistant,
        MessageType.user,
      ]);
      expect((messages.last as UserMessage).media.single.mimeType, 'image/png');
    },
  );

  test(
    'advisors run by order around the model, with a shared context',
    () async {
      final trail = <String>[];
      final chat = ChatClient.builder(model)
          .defaultAdvisors([_Recording('late', 10, trail)])
          .build();
      final response = await chat
          .prompt('x')
          .advisors(
            [_Recording('early', 1, trail)],
            params: {'conversation': 'c1'},
          )
          .call()
          .chatClientResponse();
      expect(trail, ['early in', 'late in', 'late out', 'early out']);
      expect(response.context, containsPair('conversation', 'c1'));
      expect(response.context, containsPair('early', true));
      expect(response.context, containsPair('late', true));
      expect(response.chatResponse!.text, 'Dune');
    },
  );

  test("as Spring AI's specs: a request's user and system text replace "
      "the defaults', their params, media and metadata join them; empty "
      'text keeps the default', () async {
    final a = Media.png([1]);
    final b = Media.png([2]);
    final chat = ChatClient.builder(model)
        .defaultSystem('You are {who}.', params: {'who': 'a librarian'})
        .defaultUser('About {topic}', params: {'topic': 'sand'}, media: [a])
        .build();
    await chat
        .prompt()
        .system('You are {who}, {mood}.', params: {'mood': 'kind'})
        .user('', media: [b], params: {'topic': 'Dune'})
        .call()
        .content();
    expect(
      model.lastPrompt.systemMessage!.text,
      'You are a librarian, kind.',
    );
    expect(model.lastPrompt.userMessage!.text, 'About Dune');
    expect(model.lastPrompt.userMessage!.media, hasLength(2));
  });

  test('prompt(text) is a user message before the default user text, as '
      "Spring AI's prompt(new Prompt(text)); blank text is refused", () async {
    final chat = ChatClient.builder(model).defaultUser('Be brief.').build();
    await chat.prompt('Who wrote Dune?').call().content();
    expect(
      [for (final m in model.lastPrompt.messages) m.text],
      [
        'Who wrote Dune?',
        'Be brief.',
      ],
    );
    expect(() => chat.prompt(' '), throwsArgumentError);
  });

  test('advisors of one order: the last given runs first', () async {
    final trail = <String>[];
    await ChatClient.builder(model)
        .defaultAdvisors([_Recording('first', 5, trail)])
        .build()
        .prompt('x')
        .advisors([_Recording('second', 5, trail)])
        .call()
        .content();
    expect(trail, ['second in', 'first in', 'first out', 'second out']);
  });

  test('two ToolAdvisors are refused; a memory advisor inside the loop '
      "turns the loop's own history off", () async {
    final chat = ChatClient.builder(model).build();
    expect(
      () => chat
          .prompt('x')
          .advisors([const ToolCallingAdvisor(), const ToolCallingAdvisor()])
          .call()
          .chatClientResponse(),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('At most one ToolAdvisor'),
        ),
      ),
    );
    final loop = const ToolCallingAdvisor().withConversationHistory(
      enabled: false,
    );
    expect(loop.conversationHistoryEnabled, isFalse);
    expect(
      identical(loop.withConversationHistory(enabled: false), loop),
      isTrue,
    );
  });

  test('stop sequences of a request join the defaults', () {
    final merged = const ChatOptions(
      stopSequences: ['END'],
    ).mergedWith(const ChatOptions(stopSequences: ['STOP', 'END']));
    expect(merged.stopSequences, ['END', 'STOP']);
    expect(
      const ChatOptions().mergedWith(const ChatOptions()).stopSequences,
      isNull,
    );
  });

  test("a provider's options over portable defaults keep their own "
      'settings, the defaults filling what they leave unset', () {
    final merged =
        const ChatOptions(
          temperature: 0.2,
          maxTokens: 512,
          stopSequences: ['END'],
        ).mergedWith(
          const AnthropicChatOptions(
            maxTokens: 2048,
            thinking: AnthropicThinking.adaptive(),
            effort: 'high',
            httpHeaders: {'anthropic-beta': 'files-api'},
          ),
        );
    expect(merged, isA<AnthropicChatOptions>());
    final anthropic = merged as AnthropicChatOptions;
    expect(anthropic.thinking, isNotNull);
    expect(anthropic.effort, 'high');
    expect(anthropic.httpHeaders, {'anthropic-beta': 'files-api'});
    expect(anthropic.maxTokens, 2048);
    expect(anthropic.temperature, 0.2);
    expect(anthropic.stopSequences, ['END']);
    // Portable over portable stays portable.
    expect(
      const ChatOptions().mergedWith(const ChatOptions()).runtimeType,
      ChatOptions,
    );
  });

  test('a finish reason gives its category when the provider gives none', () {
    expect(
      const ChatGenerationMetadata(finishReason: 'content_filter').category,
      FinishReasonCategory.filtered,
    );
    expect(
      const ChatGenerationMetadata(finishReason: 'end_turn').category,
      FinishReasonCategory.completed,
    );
    expect(
      const ChatGenerationMetadata(finishReason: 'MAX_TOKENS').category,
      FinishReasonCategory.truncated,
    );
    expect(
      const ChatGenerationMetadata(finishReason: 'weird').category,
      FinishReasonCategory.other,
    );
    expect(
      ChatGenerationMetadata.empty.category,
      FinishReasonCategory.unspecified,
    );
    expect(
      const ChatGenerationMetadata(
        finishReason: 'stop',
        category: FinishReasonCategory.toolCall,
      ).category,
      FinishReasonCategory.toolCall,
    );
  });

  test('a chain copy runs the rest again (as the tool loop does)', () async {
    model
      ..reset()
      ..respond('first')
      ..respond('second');
    final looping = _Looping();
    final response = await ChatClient.create(model)
        .prompt('x')
        .advisors([looping])
        .call()
        .content();
    expect(response, 'second');
    expect(model.prompts, hasLength(2));
  });

  test('options merge over the defaults; tools and context join', () async {
    final chat = ChatClient.builder(model)
        .defaultOptions(const ChatOptions(model: 'big', maxTokens: 100))
        .defaultTools([_Tool('a')])
        .defaultToolContext({'user': 'ann'})
        .build();
    await chat
        .prompt('x')
        .options(const ChatOptions(maxTokens: 10))
        .tools([_Tool('b')])
        .toolContext({'tenant': 't'})
        .call()
        .content();
    final options = model.lastPrompt.options!;
    expect(options.model, 'big');
    expect(options.maxTokens, 10);
    expect(options.toolCallbacks.map((t) => t.definition.name), ['a', 'b']);
    expect(options.toolContext, {'user': 'ann', 'tenant': 't'});
  });

  test('two tools of one name are an error', () {
    final chat = ChatClient.builder(model).defaultTools([_Tool('a')]).build();
    expect(
      () => chat.prompt('x').tools([_Tool('a')]),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', contains('"a"')),
      ),
    );
    expect(
      () => chat.prompt('x').tools([Object()]),
      throwsArgumentError,
    );
  });

  test('stream: the text as it is written, through stream advisors', () async {
    model
      ..reset()
      ..respondStream(['Du', 'ne']);
    final trail = <String>[];
    final pieces = await ChatClient.create(model)
        .prompt('x')
        .advisors([_Recording('a', 0, trail)])
        .stream()
        .content()
        .toList();
    expect(pieces, ['Du', 'ne']);
    // after runs on the chunk that ends the stream only, as Spring AI's.
    expect(trail, ['a in', 'a out']);
  });

  test('promptOf starts from a prompt; mutate keeps the defaults', () async {
    final chat = ChatClient.builder(model).defaultSystem('S').build();
    await chat
        .promptOf(
          Prompt([
            UserMessage('from a prompt'),
          ], options: const ChatOptions(model: 'm')),
        )
        .call()
        .content();
    expect(model.lastPrompt.messages.last.text, 'from a prompt');
    expect(model.lastPrompt.options!.model, 'm');
    await chat.mutate().defaultUser('U').build().prompt().call().content();
    expect(model.lastPrompt.systemMessage!.text, 'S');
    expect(model.lastPrompt.userMessage!.text, 'U');
  });
}

/// Calls the rest of the chain twice and keeps the second answer.
final class _Looping implements CallAdvisor {
  @override
  String get name => 'Looping';

  @override
  int get order => 0;

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    await chain.copy(this).nextCall(request);
    return await chain.copy(this).nextCall(request);
  }
}
