// The prompt cache: a long prompt read once, its beginning reused.
//
//   dart run bin/main.dart --spring.profiles.active=prompt-cache
//
// A model reads a prompt before it answers. When the next prompt begins
// the same way, the server keeps what it read of that beginning and reads
// only the rest: the answer starts sooner, and a paid provider bills the
// cached tokens for less. Ollama does it by itself while the model is
// loaded (`keep-alive` in lib/resources/application-prompt-cache.yml);
// OpenAI, Google and DeepSeek too; Anthropic when
// `spring.ai.anthropic.chat.cache-options.strategy` says where (see the
// README). Every provider's cached tokens are `Usage.cacheReadInputTokens`.
//
// What keeps the beginning the same is the request: the long, fixed part
// first (the system text), what changes last (the question).
import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// A long, fixed system text: the same beginning for every question.
final String _rules = [
  'You are the Lantern Library assistant. Answer in one short sentence.',
  'Open on weekdays 9:00-18:00, on Saturday 10:00-16:00, closed on Sunday.',
  'Food is allowed only in the café on the second floor.',
  'A reader may borrow up to five books, for three weeks.',
  for (var i = 1; i <= 60; i++)
    'Rule $i: be polite, precise and brief; never invent a book or a rule.',
].join('\n');

@Component()
@Profile(['prompt-cache'])
@Log()
class PromptCacheChapter implements ApplicationRunner {
  PromptCacheChapter(this.builder);

  final ChatClientBuilder builder;

  @override
  Future<void> run(ApplicationArguments args) async {
    final chat = builder.defaultSystem(_rules).build();
    for (final question in [
      'When does the library open?',
      'Can I eat in the reading room?',
      'How many books may I borrow?',
    ]) {
      final watch = Stopwatch()..start();
      final response = await chat.prompt(question).call().chatResponse();
      final usage = response!.metadata.usage;
      log.info(
        '$question ${response.text} (${usage.promptTokens} prompt tokens, '
        '${usage.cacheReadInputTokens ?? 0} of them from the cache, '
        '${watch.elapsedMilliseconds} ms)',
      );
    }
  }
}
