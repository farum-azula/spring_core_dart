// An MCP server: the application's tools, resources and prompts for any
// MCP client (an IDE, Claude Desktop, another application).
//
//   dart run bin/main.dart --spring.profiles.active=mcp-server
//
// A client starts it as a process (the mcp-client chapter does): the
// chapter has no runner, the server serves on stdin and stdout until the
// client closes them. Declarative: `@McpTool`, `@McpResource` and
// `@McpPrompt` methods of a bean (LibraryMcp); the generator writes their
// schemas, the starter serves them. `ttlMs` and `cacheScope` tell a client
// of the 2026-07-28 revision (over HTTP, `protocol: modern`) how long and
// to whom a resource may be cached. Programmatic: a specification bean
// made in code (McpSpecifications).
import 'package:ai_guide/src/mcp_server/catalog_book.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Declarative: the library's MCP methods.
@Component()
@Profile(['mcp-server'])
class LibraryMcp {
  static const _catalog = [
    CatalogBook(title: 'Dune', author: 'Frank Herbert', onShelf: true),
    CatalogBook(title: 'Solaris', author: 'Stanisław Lem', onShelf: false),
  ];

  @McpTool(description: 'Find a book of the catalog by a word of its title')
  List<CatalogBook> findBooks(
    @McpToolParam(description: 'A word of the title') String word,
  ) => [
    for (final book in _catalog)
      if (book.title.toLowerCase().contains(word.toLowerCase())) book,
  ];

  /// Changes once a day: a client may keep it an hour, shared caches too.
  @McpResource(
    uri: 'library://opening-hours',
    description: 'When the library is open',
    ttlMs: 3600000,
    cacheScope: McpCacheScope.public,
  )
  String openingHours() => 'Weekdays 9:00-18:00, Saturday 10:00-16:00.';

  @McpPrompt(description: 'Ask for a recommendation in a genre')
  String recommend(
    @McpArg(description: 'The genre', required: true) String genre,
  ) => 'Recommend one $genre book of the Lantern Library catalog.';
}
