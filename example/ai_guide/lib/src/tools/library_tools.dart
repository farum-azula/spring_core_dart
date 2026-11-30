import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Declarative: the library's tools, methods of a bean.
@Component()
@Profile(['tools'])
@Log()
class LibraryTools {
  final _shelf = {'Dune': true, 'Solaris': false};

  @Tool(description: 'Whether a book is on the shelf now, by its title')
  bool isAvailable(@ToolParam(description: 'The book title') String title) {
    log.info('the model calls isAvailable($title)');
    return _shelf[title] ?? false;
  }

  /// The reader comes from the tool context, not from the model.
  @Tool(description: 'Lend a book that is on the shelf to the reader')
  String lend(String title, ToolContext context) {
    final reader = context.values['reader'];
    log.info('the model calls lend($title) for $reader');
    _shelf[title] = false;
    return 'Lent "$title" to $reader for three weeks';
  }
}
