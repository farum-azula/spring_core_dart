// A provider's options mutated keep their type and their own settings.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

void main() {
  test("mutate() keeps a provider's options and type", () {
    const options = AnthropicChatOptions(
      model: 'claude-sonnet-5-5',
      maxTokens: 1000,
      effort: 'high',
    );
    final mutated = options.mutate().maxTokens(2000).build();
    expect(mutated, isA<AnthropicChatOptions>());
    mutated as AnthropicChatOptions;
    expect(mutated.maxTokens, 2000);
    expect(mutated.model, 'claude-sonnet-5-5');
    expect(mutated.effort, 'high');
    expect(
      const ChatOptions(model: 'x').mutate().model('y').build().model,
      'y',
    );
  });
}
