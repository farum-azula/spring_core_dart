// Spring AI in a Spring Boot application, on a local Ollama: a ChatClient
// from the ChatClientBuilder bean, a call, a tool of a bean (`@Tool`) the
// model calls, and an answer read as a Dart value (`entity<T>()`, the
// model told the JSON Schema the generator writes for the class). The
// provider is the one `spring.ai.model.chat` names in
// example/lib/resources/application.yml: only its code is in the build.
//
//   ollama pull qwen3:1.7b
//   dart run build_runner build
//   dart run example/example.dart
//
// What it prints goes through Spring's logger (`@Log()`), at the levels of
// `logging.level.*` in the same file. The guide, a chapter per feature
// (RAG, sessions, MCP, ...), is the repository's example/ai_guide.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

import 'spring_gen/example.spring.dart';
import 'spring_gen/log.spring.dart';

/// A book as the model describes it.
@Introspected()
class Book {
  const Book({required this.title, required this.author, required this.year});

  @JsonPropertyDescription('The title, as printed on the cover')
  final String title;

  @JsonPropertyDescription("The author's full name")
  final String author;

  @JsonPropertyDescription('The year of the first edition')
  final int year;
}

/// The library's shelf: its `@Tool` method is a tool the model may call.
@Component()
@Log()
class Shelf {
  final _onShelf = {'Dune': true, 'Solaris': false};

  @Tool(description: 'Whether a book is on the shelf now, by its title')
  bool isOnShelf(@ToolParam(description: 'The book title') String title) {
    log.debug('the model calls isOnShelf($title)');
    return _onShelf[title] ?? false;
  }
}

/// Asks the model three times once the application has started.
@Component()
@Log()
class Librarian implements ApplicationRunner {
  Librarian(this.builder, this.shelf);

  /// A new builder of its own, set up from `spring.ai.*`.
  final ChatClientBuilder builder;
  final Shelf shelf;

  @override
  Future<void> run(ApplicationArguments args) async {
    final chat = builder.build();

    final answer = await chat
        .prompt('Recommend a book for a rainy evening, in one sentence.')
        .call()
        .content();
    log.info('call: $answer');

    final onShelf = await chat
        .prompt('Is Solaris on the shelf now?')
        .tools([shelf])
        .call()
        .content();
    log.info('tool: $onShelf');

    final dune = await chat.prompt('The novel Dune.').call().entity<Book>();
    log.info('entity: ${dune.title} by ${dune.author} (${dune.year})');
  }
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await runApplicationAsync(args);
  await context.closeAsync();
}
