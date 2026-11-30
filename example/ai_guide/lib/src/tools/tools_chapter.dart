// Tools: the model calls the application's code, and answers with what
// it returned.
//
//   dart run bin/main.dart --spring.profiles.active=tools
//
// Declarative: `@Tool` methods of a bean (LibraryTools); the bean itself
// is given to the request. Programmatic: a `FunctionToolCallback` made in
// code. Values the model never sees (who the reader is) reach the tools as
// their `ToolContext`.
import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:ai_guide/src/tools/library_tools.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
@Profile(['tools'])
@Log()
class ToolsChapter implements ApplicationRunner {
  ToolsChapter(this.builder, this.library);

  final ChatClientBuilder builder;
  final LibraryTools library;

  @override
  Future<void> run(ApplicationArguments args) async {
    final chat = builder
        .defaultSystem(
          'You are the library assistant. Act with the tools: call them, do '
          'not only say what you would do.',
        )
        .build();

    final lent = await chat
        .prompt('Please lend me Dune.')
        .tools([library])
        .toolContext({'reader': 'Ann'})
        .call()
        .content();
    log.info('Tools of a bean (@Tool), with a tool context: $lent');

    // Programmatic: a tool written as a function, with its input schema.
    final openingHours = FunctionToolCallback<Map<String, Object?>, String>(
      name: 'openingHours',
      description: 'The opening hours of the library on a day of the week',
      inputSchema: const {
        'type': 'object',
        'properties': {
          'day': {'type': 'string', 'description': 'The day, in English'},
        },
        'required': ['day'],
      },
      function: (input, _) {
        log.info('the model calls openingHours(${input['day']})');
        return input['day'] == 'Sunday' ? 'Closed' : 'From 9:00 to 18:00';
      },
    );
    final hours = await chat
        .prompt('When does the library open on Monday?')
        .tools([openingHours])
        .call()
        .content();
    log.info('A tool made in code (FunctionToolCallback): $hours');
  }
}
