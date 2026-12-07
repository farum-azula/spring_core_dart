// Tool search: the index by words, the loop that sends only toolSearchTool
// first and then the tools found, eviction, and the module of
// spring.ai.chat.client.tool-search-advisor.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

final class _Tool implements ToolCallback {
  _Tool(this.name, this.description);

  final String name;
  final String description;
  int calls = 0;

  @override
  ToolDefinition get definition => ToolDefinition(
    name: name,
    description: description,
    inputSchema: const {'type': 'object'},
  );

  @override
  ToolMetadata get metadata => const ToolMetadata();

  @override
  String call(String arguments, [ToolContext? context]) {
    calls++;
    return '$name done';
  }
}

List<String> _sentTools(Prompt prompt) => [
  for (final tool in prompt.options!.toolCallbacks) tool.definition.name,
];

void main() {
  test('the regex index: words, names over descriptions, stop words', () async {
    final index = RegexToolIndex();
    await index.indexTools('s', const [
      ToolReference(toolName: 'weather', summary: 'Gets the forecast'),
      ToolReference(toolName: 'books', summary: 'Finds books about weather'),
      ToolReference(toolName: 'mail', summary: 'Sends an email'),
    ]);
    final found = await index.search(
      const ToolSearchRequest('s', 'what is the weather'),
    );
    expect(found.toolReferences.map((t) => t.toolName), ['weather', 'books']);
    expect(RegexToolIndex.patternOf('the weather of Paris'), '(weather|paris)');
    expect(RegexToolIndex.patternOf('a'), '(a)');
    expect(
      (await index.search(const ToolSearchRequest('other', 'weather')))
          .toolReferences,
      isEmpty,
    );
    await index.clearIndex('s');
    expect(index.size('s'), 0);
  });

  test('the loop sends toolSearchTool, then the tools it found', () async {
    final weather = _Tool('weather', 'Gets the weather forecast of a city');
    final mail = _Tool('mail', 'Sends an email');
    final model = MockChatModel()
      ..respondToolCalls([
        const ToolCallPart(
          id: 's1',
          name: 'toolSearchTool',
          arguments: '{"query":"weather forecast"}',
        ),
      ])
      ..respondToolCalls([
        const ToolCallPart(id: 'w1', name: 'weather', arguments: '{}'),
      ])
      ..respond('Sunny.');
    final chat = ChatClient.builder(model)
        .toolCallingAdvisor(
          ToolSearchToolCallingAdvisor(toolIndex: RegexToolIndex()),
        )
        .defaultTools([weather, mail])
        .build();
    final answer = await chat
        .prompt('Weather in Paris?')
        .advisors([], params: SessionAdvisors.session('s'))
        .call()
        .content();
    expect(answer, 'Sunny.');
    expect(_sentTools(model.prompts[0]), ['toolSearchTool']);
    expect(
      model.prompts[0].systemMessage!.text,
      ToolSearchToolCallingAdvisor.defaultSystemMessageSuffix,
    );
    expect(_sentTools(model.prompts[1]), ['toolSearchTool', 'weather']);
    expect(weather.calls, 1);
    expect(mail.calls, 0);
    expect(
      () => chat.prompt('No session').call().content(),
      throwsStateError,
    );
  });

  test('a tool search whose result is no JSON (its arguments were not '
      'JSON) finds no tools; the loop goes on', () async {
    final weather = _Tool('weather', 'Gets the weather forecast of a city');
    final model = MockChatModel()
      ..respondToolCalls([
        const ToolCallPart(
          id: 's1',
          name: 'toolSearchTool',
          arguments: '{not json',
        ),
      ])
      ..respond('Which city?');
    final chat = ChatClient.builder(model)
        .toolCallingAdvisor(
          ToolSearchToolCallingAdvisor(toolIndex: RegexToolIndex()),
        )
        .defaultTools([weather])
        .build();
    final answer = await chat
        .prompt('Weather?')
        .advisors([], params: SessionAdvisors.session('s'))
        .call()
        .content();
    expect(answer, 'Which city?');
    expect(model.prompts, hasLength(2));
    final result = (model.prompts[1].messages.last as ToolResponseMessage)
        .responses
        .single;
    expect(result.name, 'toolSearchTool');
    expect(_sentTools(model.prompts[1]), ['toolSearchTool']);
    expect(weather.calls, 0);
  });

  test('eviction: the least recently used, the old', () {
    final lru = LruEvictionStrategy(2);
    expect(lru.onAccess('a'), isEmpty);
    expect(lru.onAccess('b'), isEmpty);
    expect(lru.onAccess('a'), isEmpty);
    expect(lru.onAccess('c'), {'b'});
    expect(const AlwaysEvictStrategy().onAccess('x'), {'x'});
    final ttl = TtlEvictionStrategy(Duration.zero)..onAccess('old');
    expect(ttl.onAccess('new'), {'old'});
  });

  test('the module: the clients take the tool search loop', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiToolSearchAutoConfiguration)
        .withPropertyValues([
          'spring.ai.chat.client.tool-search-advisor.enabled=true',
          'spring.ai.chat.client.tool-search-advisor.max-results=3',
        ])
        .withBean<ChatModel>(MockChatModel.new)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          expect(context.getBean<ToolIndex>(), isA<RegexToolIndex>());
          final model = context.getBean<ChatModel>() as MockChatModel
            ..respond('ok');
          await context
              .getBean<ChatClientBuilder>()
              .build()
              .prompt('x')
              .tools([_Tool('weather', 'Gets the weather')])
              .advisors([], params: SessionAdvisors.session('s'))
              .call()
              .content();
          expect(_sentTools(model.lastPrompt), ['toolSearchTool']);
        });
  });
}
