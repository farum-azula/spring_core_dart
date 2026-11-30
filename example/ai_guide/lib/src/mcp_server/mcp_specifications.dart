import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Programmatic: a tool written as a specification, as a bean.
@Configuration()
@Profile(['mcp-server'])
class McpSpecifications {
  @Bean()
  McpToolSpecification readerCount() => McpToolSpecification(
    const McpToolDefinition(
      name: 'readerCount',
      description: 'How many readers are in the library now',
      inputSchema: {'type': 'object'},
    ),
    (request, context) => McpCallToolResult.text('42'),
  );
}
