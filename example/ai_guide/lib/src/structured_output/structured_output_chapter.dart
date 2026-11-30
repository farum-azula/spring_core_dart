// Structured output: the answer as a Dart value, not as text.
//
//   dart run bin/main.dart --spring.profiles.active=structured-output
//
// `entity<T>()` tells the model the JSON Schema of `T` (written by the
// generator from the class and its `@JsonPropertyDescription`s, see Book)
// and reads its JSON with the application's ObjectMapper.
// `validateSchema` asks again when the answer does not fit;
// `useProviderStructuredOutput` gives the schema to the provider itself
// (Ollama's `format`) instead of the prompt.
import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:ai_guide/src/structured_output/book.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
@Profile(['structured-output'])
@Log()
class StructuredOutputChapter implements ApplicationRunner {
  StructuredOutputChapter(this.builder);

  final ChatClientBuilder builder;

  @override
  Future<void> run(ApplicationArguments args) async {
    final chat = builder.build();

    final dune = await chat
        .prompt('The novel Dune.')
        .call()
        .entity<Book>(validateSchema: true);
    log.info('One value, checked against its schema: $dune');

    final books = await chat
        .prompt('Two classic science fiction novels.')
        .call()
        .entity<List<Book>>(type: const ListType(ClassType<Book>()));
    log.info('A list, of a generic type: ${books.join('; ')}');

    final emma = await chat
        .prompt('The novel Emma.')
        .call()
        .entity<Book>(useProviderStructuredOutput: true);
    log.info("The provider's own structured output (Ollama's format): $emma");

    // Programmatic: a converter of the starter instead of a class.
    final facts = await chat
        .prompt('Three facts about the author of Dune, as a JSON object.')
        .call()
        .entityWith(const MapOutputConverter());
    log.info('A map, with a converter: $facts');
  }
}
