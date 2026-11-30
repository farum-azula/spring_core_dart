import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Declarative: the reader's id may go to the MCP servers (as `_meta`),
/// nothing else of the tool context.
@Configuration()
@Profile(['mcp-client'])
class McpConfiguration {
  @Bean()
  ToolContextToMcpMetaConverter mcpMeta() => ToolContextToMcpMetaConverter.of(
    (context) => {'reader': ?context.values['reader']},
  );
}
