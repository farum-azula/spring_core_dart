// An application with a bean of @Tool methods: the generator lists them in
// the bean's definition (../spring_gen/app/tools_app.spring.dart, from
// `dart run build_runner build`), and the AI starter makes their tools.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

import '../spring_gen/app/tools_app.spring.dart';

@Introspected()
class Book {
  const Book({required this.isbn, required this.title});

  final String isbn;
  final String title;
}

/// What the model is asked for with every call of an augmented tool.
@Introspected()
class Reasoning {
  const Reasoning({required this.innerThought, this.confidence});

  @JsonPropertyDescription('Why you call this tool, step by step')
  final String innerThought;

  @JsonPropertyDescription('How sure you are, from 0 to 1')
  final double? confidence;
}

/// The catalog's tools.
@Component()
class CatalogTools {
  final List<String> calls = [];

  @Tool(description: 'Finds books by a phrase')
  Future<List<Book>> findBooks(
    @ToolParam(description: 'Words of the title')
    @Length(min: 2)
    String phrase, {
    @Min(1) int limit = 5,
  }) async {
    calls.add('findBooks($phrase, $limit)');
    return [const Book(isbn: '978-0', title: 'Dune')].take(limit).toList();
  }

  @Tool(name: 'reserve', returnDirect: true)
  String reserveBook(String isbn, ToolContext context) {
    calls.add('reserve($isbn, ${context.values['user']})');
    return 'Reserved $isbn for ${context.values['user']}';
  }

  @Tool(requiresConfirmation: true)
  void deleteBook(String isbn) => calls.add('delete($isbn)');
}

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
