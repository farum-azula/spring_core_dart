// Where @Tool and @ToolParam go: @Tool on a public instance method of a
// bean, @ToolParam on a parameter of a @Tool method; the MCP server's
// @McpTool, @McpResource, @McpPrompt and @McpComplete the same, with
// @McpToolParam and @McpArg on their parameters; the MCP client's
// @McpSampling, @McpElicitation, @McpLogging, @McpProgress and
// list-changed handlers on a method of a bean too; elsewhere the build
// fails, naming what to change.
import 'package:test/test.dart';

import '../support/placements.dart';

void main() {
  group('misplaced', () {
    misplacedCases({
      '@Tool in a class that is no bean': (
        "class Tools { @Tool(description: 'x') String find() => ''; }",
        ['@Tool on Tools.find, and Tools is no bean'],
      ),
      '@Tool on a getter': (
        "@Component() class T { @Tool(description: 'x') int get count => 1; }",
        ['@Tool on the getter T.count: it goes on a method, where a model'],
      ),
      '@ToolParam on a method without @Tool': (
        '@Component() class T { String find(@ToolParam() String q) => q; }',
        ['@ToolParam'],
      ),
      '@McpTool in a class that is no bean': (
        "class Tools { @McpTool(description: 'x') String find() => ''; }",
        ['@McpTool on Tools.find, and Tools is no bean'],
      ),
      '@McpResource on a getter': (
        "@Component() class T { @McpResource(uri: 'a://b') int get n => 1; }",
        ['@McpResource on the getter T.n'],
      ),
      '@McpToolParam on a method without @McpTool': (
        '@Component() class T { String find(@McpToolParam() String q) => q; }',
        ['@McpToolParam'],
      ),
      '@McpArg on a method without @McpPrompt': (
        '@Component() class T { String find(@McpArg() String q) => q; }',
        ['@McpArg'],
      ),
      '@McpSampling in a class that is no bean': (
        "class Handlers { @McpSampling(clients: ['a']) "
            'McpCreateMessageResult? sample(McpCreateMessageRequest r) => '
            'null; }',
        ['@McpSampling on Handlers.sample, and Handlers is no bean'],
      ),
      '@McpLogging on a getter': (
        "@Component() class T { @McpLogging(clients: ['a']) int get n => 1; }",
        ['@McpLogging on the getter T.n'],
      ),
      '@McpToolListChanged on a static method': (
        '@Component() class T { @McpToolListChanged(clients: []) '
            'static void changed(List<McpToolDefinition> tools) {} }',
        ['@McpToolListChanged'],
      ),
    });
  });

  placedCase('in their places they build', '''
@Component()
class CatalogTools {
  @Tool(description: 'Finds books')
  Future<List<String>> findBooks(
    @ToolParam(description: 'The phrase') String phrase, {
    int limit = 5,
  }) async => [phrase];

  @Tool(returnDirect: true)
  String reserve(String isbn, ToolContext context) => isbn;
}

@Component()
class LibraryMcp {
  @McpTool(description: 'Finds a book')
  Future<String> findBook(
    @McpToolParam(description: 'The ISBN') String isbn,
    McpRequestContext context,
    @McpProgressToken() Object? token,
  ) async => isbn;

  @McpResource(uri: 'books://{isbn}')
  String book(String isbn) => isbn;

  @McpPrompt(description: 'Summarize')
  String summarize(@McpArg(required: true) String isbn) => isbn;

  @McpComplete(prompt: 'summarize')
  List<String> isbns(String prefix) => [prefix];
}

@Component()
class LibraryClientHandlers {
  @McpSampling(clients: ['books'])
  Future<McpCreateMessageResult> sample(McpCreateMessageRequest r) async =>
      McpCreateMessageResult.text('ok', model: 'm');

  @McpElicitation(clients: ['books'])
  McpElicitResult elicit(McpElicitRequest r) =>
      const McpElicitResult(McpElicitAction.decline);

  @McpLogging(clients: ['books'])
  void log(McpLoggingMessage message) {}

  @McpProgress(clients: ['books'])
  void progress(McpProgressNotification notification) {}

  @McpToolListChanged(clients: [])
  void tools(List<McpToolDefinition> tools) {}

  @McpResourceListChanged(clients: ['books'])
  void resources(List<McpResourceDefinition> resources) {}

  @McpPromptListChanged(clients: ['books'])
  void prompts(List<McpPromptDefinition> prompts) {}
}
''');
}
