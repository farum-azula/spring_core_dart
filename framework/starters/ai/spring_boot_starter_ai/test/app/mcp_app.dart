// An application with a bean of MCP methods: the generator lists them in
// the bean's definition (../spring_gen/app/mcp_app.spring.dart, from
// `dart run build_runner build`), and the AI starter makes them the MCP
// server's tools, resources, prompts and completions.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

import '../spring_gen/app/mcp_app.spring.dart';

@Introspected()
class Shelf {
  const Shelf({required this.name, required this.books});

  final String name;
  final List<String> books;
}

/// The library's MCP methods.
@Component()
class LibraryMcp {
  final List<String> calls = [];

  @McpTool(description: 'Find a book by its ISBN')
  Future<String> findBook(
    @McpToolParam(description: 'ISBN-10 or ISBN-13')
    @Length(min: 10)
    String isbn,
    McpRequestContext context,
  ) async {
    context.progress(1, total: 1);
    calls.add('findBook($isbn)');
    return 'Dune ($isbn)';
  }

  @McpTool(
    name: 'shelf',
    annotations: McpToolAnnotations(readOnlyHint: true),
    generateOutputSchema: true,
  )
  Shelf shelfOf(String name, {int limit = 2}) => Shelf(
    name: name,
    books: ['Dune', 'Solaris', 'Ubik'].take(limit).toList(),
  );

  @McpResource(uri: 'library://catalog', description: 'The whole catalog')
  String catalog() => 'Dune, Solaris';

  @McpResource(uri: 'library://shelves/{name}', mimeType: 'application/json')
  Shelf shelf(String name) => Shelf(name: name, books: const ['Dune']);

  @McpPrompt(description: 'Summarize a book for a reader')
  String summarize(
    @McpArg(description: 'The ISBN', required: true) String isbn, [
    String? tone,
  ]) => 'Summarize the book $isbn${tone == null ? '' : ' in a $tone tone'}.';

  @McpComplete(prompt: 'summarize')
  List<String> isbns(String prefix) => [
    for (final isbn in ['9780441013593', '9780547928227'])
      if (isbn.startsWith(prefix)) isbn,
  ];

  /// A multi round-trip tool of 2026-07-28: it asks the client's user
  /// first, and books on the retry with the answer.
  @McpTool(name: 'book_room', description: 'Book a reading room')
  McpCallToolOutcome bookRoom(McpRequestContext context, int seats) {
    final confirmation = context.elicitResult('confirm');
    if (confirmation == null) {
      return McpInputRequiredResult.elicit(
        'confirm',
        McpElicitRequest(
          'Book a reading room for $seats?',
          requestedSchema: const {
            'type': 'object',
            'properties': {
              'ok': {'type': 'boolean'},
            },
          },
        ),
        requestState: 'seats=$seats',
      );
    }
    final booked =
        confirmation.action == McpElicitAction.accept &&
        confirmation.content?['ok'] == true;
    return McpCallToolResult.text(
      booked ? 'Booked (${context.requestState})' : 'Not booked',
    );
  }
}

/// MCP methods with the attributes of 2026-07-28: a header, required
/// capabilities, `_meta`, cache hints.
@Component()
class ArchiveMcp {
  @McpTool(
    description: 'Find a book in a region',
    meta: {'ui': 'compact'},
    requiredCapabilities: [McpClientCapability.elicitationForm],
  )
  String findIn(
    @McpToolParam(description: 'The region', header: true) String region,
    String isbn,
    McpMeta meta,
  ) => '$isbn in $region (${meta['tenant']})';

  @McpResource(
    uri: 'archive://index',
    annotations: McpAnnotations(
      audience: [McpRole.assistant],
      priority: 0.8,
      lastModified: '2026-11-29T10:00:00Z',
    ),
    meta: {'source': 'archive'},
    ttlMs: 60000,
    cacheScope: McpCacheScope.public,
  )
  String index() => 'Dune';

  @McpPrompt(
    description: 'Ask the model',
    meta: {'kind': 'ask'},
    requiredCapabilities: [McpClientCapability.sampling],
  )
  String ask(String topic) => 'Ask about $topic';
}

/// The handlers of the MCP client of the connection `books`.
@Component()
class BooksClientHandlers {
  final messages = <McpLoggingMessage>[];
  final progress = <McpProgressNotification>[];
  final tools = <List<McpToolDefinition>>[];

  @McpSampling(clients: ['books'])
  McpCreateMessageResult sample(McpCreateMessageRequest request) {
    final asked = request.messages.single.content.single as McpTextContent;
    return McpCreateMessageResult.text(
      'Sampled: ${asked.text}',
      model: 'test-model',
    );
  }

  @McpElicitation(clients: ['books'])
  Future<McpElicitResult> elicit(McpElicitRequest request) async =>
      const McpElicitResult(McpElicitAction.accept, content: {'name': 'Ana'});

  @McpLogging(clients: ['books'])
  void log(McpLoggingMessage message) => messages.add(message);

  @McpProgress(clients: ['books'])
  void onProgress(McpProgressNotification notification) =>
      progress.add(notification);

  @McpToolListChanged(clients: [])
  void toolsChanged(List<McpToolDefinition> changed) => tools.add(changed);
}

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
