// An MCP client: the tools of MCP servers for the application's model.
//
//   dart run bin/main.dart --spring.profiles.active=mcp-client
//
// The client starts this same application with the mcp-server profile as
// a process (the connection `library` of
// lib/resources/application-mcp-client.yml). Declarative: the starter's
// `McpToolCallbackProvider` bean gives the servers' tools to a request; a
// `ToolContextToMcpMetaConverter` bean (McpConfiguration) says which tool
// context values go to the servers (none by default). Programmatic: the
// server's resources and tools used directly through its `McpClient`.
import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
@Profile(['mcp-client'])
@Log()
class McpClientChapter implements ApplicationRunner {
  McpClientChapter(this.builder, this.mcpTools, this.clients);

  final ChatClientBuilder builder;
  final McpToolCallbackProvider mcpTools;
  final McpClients clients;

  @override
  Future<void> run(ApplicationArguments args) async {
    // Resolved as a request would (a 2026-07-28 connection's tools are
    // listed for each request; the `library` stdio server's ahead).
    for (final tool in await mcpTools.resolveToolCallbacks()) {
      log.info(
        "The server's tool ${tool.definition.name}: "
        '${tool.definition.description}',
      );
    }

    final answer = await builder
        .build()
        .prompt('Is Dune in the catalog, and is it on the shelf?')
        .tools([mcpTools])
        .toolContext({'reader': 'ann', 'password': 'never sent'})
        .call()
        .content();
    log.info('The model calls them: $answer');

    // Programmatic: the server's client, a resource read and a tool called
    // without a model.
    final library = clients['library'];
    final hours = await library.readResource('library://opening-hours');
    for (final content in hours.contents.whereType<McpTextResourceContents>()) {
      log.info('The client reads ${content.uri}: ${content.text}');
    }
    final count = await library.callTool('readerCount', const {});
    log.info(
      'The client calls readerCount: '
      '${count.content.map((c) => c.toJson()['text']).join()}',
    );
  }
}
