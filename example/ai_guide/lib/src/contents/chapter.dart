/// A chapter of the guide: the profile that runs it and what it shows.
final class Chapter {
  const Chapter(this.profile, this.shows);

  /// The Spring profile, `--spring.profiles.active=<profile>`.
  final String profile;

  /// What the chapter shows, in a line.
  final String shows;
}

/// The chapters, in reading order.
const chapters = [
  Chapter(
    'chat',
    'ChatClient: a call, a stream, template params, a Prompt with '
        "the provider's options, the usage",
  ),
  Chapter(
    'tools',
    '@Tool methods of a bean, a FunctionToolCallback, a ToolContext',
  ),
  Chapter(
    'structured-output',
    "entity<T>() checked against its schema, a list, Ollama's format, "
        'a converter',
  ),
  Chapter(
    'rag',
    'ETL into a vector store, QuestionAnswerAdvisor, '
        'RetrievalAugmentationAdvisor',
  ),
  Chapter(
    'sessions',
    'a conversation remembered: SessionRepository, SessionMemoryAdvisor',
  ),
  Chapter(
    'mcp-server',
    'an MCP server on stdio: @McpTool, @McpResource, @McpPrompt '
        '(started by mcp-client)',
  ),
  Chapter(
    'mcp-client',
    'an MCP client: the mcp-server chapter as a process, its tools for '
        'the model',
  ),
  Chapter(
    'prompt-cache',
    'a long fixed system text, its tokens read from the cache',
  ),
];
