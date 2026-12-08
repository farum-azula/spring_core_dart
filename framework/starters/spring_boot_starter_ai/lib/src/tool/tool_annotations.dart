import 'package:spring_boot_dart/spring_boot_dart.dart'
    show BeanMethodAnnotation;
import 'package:spring_boot_starter_ai/src/tool/tool_call_result_converter.dart';

/// Makes a method of a bean a tool a model may call: give the bean to a
/// request's tools (`ChatClientRequestSpec.tools`) or a client's
/// (`ChatClientBuilder.defaultTools`) and the model sees the method's
/// [name], [description] and the JSON Schema of its parameters.
///
/// The generator writes the schema and the call from the method, without
/// reflection: each parameter's type, nullability and default, its
/// `@ToolParam` description, its validation constraints (`@Length`, `@Min`,
/// ...). A parameter of type `ToolContext` receives the call's context and
/// is not in the schema. The method may return a `Future`.
///
/// ```dart
/// @Introspected()
/// class Book {
///   Book(this.title, this.author);
///   final String title;
///   final String author;
/// }
///
/// @Component()
/// class CatalogTools {
///   final List<Book> _books = [
///     Book('Solaris', 'Stanislaw Lem'),
///     Book('The Left Hand of Darkness', 'Ursula K. Le Guin'),
///   ];
///
///   @Tool(description: 'Finds books in the catalog by a phrase')
///   List<Book> findBooks(
///     @ToolParam(description: 'Words of the title or the author')
///     String phrase, {
///     @Min(1) int limit = 5,
///   }) => _books
///       .where((book) => '${book.title} ${book.author}'.contains(phrase))
///       .take(limit)
///       .toList();
/// }
///
/// Future<String?> recommend(ChatClient chat, CatalogTools tools) =>
///     chat.prompt('Something about space').tools([tools]).call().content();
/// ```
///
/// Spring AI (Java): `@Tool` (`name`, `description`, `returnDirect`,
/// `resultConverter`, and 2.1's `requiresConfirmation`); Spring finds the
/// methods by reflection.
@BeanMethodAnnotation()
class Tool {
  /// The method as a tool.
  const Tool({
    this.name,
    this.description = '',
    this.returnDirect = false,
    this.requiresConfirmation = false,
    this.resultConverter,
  });

  /// The tool's name; the method's name by default. Unique among the
  /// tools of a request.
  final String? name;

  /// What the tool does, for the model to decide when to call it.
  final String description;

  /// Whether the result goes straight to the caller.
  final bool returnDirect;

  /// Whether a call waits for the application's decision first.
  final bool requiresConfirmation;

  /// What turns the result into text; JSON by default.
  final ToolCallResultConverter? resultConverter;
}

/// Describes a parameter of a `@Tool` method for the model.
///
/// Spring AI (Java): `@ToolParam` (`description`, `required`).
class ToolParam {
  /// The parameter's [description]; [required] false makes it optional in
  /// the schema (give the parameter a default or a nullable type).
  const ToolParam({this.description = '', this.required = true});

  /// What the parameter is.
  final String description;

  /// Whether the model must give it.
  final bool required;
}
