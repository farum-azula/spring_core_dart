/// What a model is told about a tool: its [name], what it does
/// ([description]) and the JSON Schema of its arguments ([inputSchema]).
///
/// Spring AI (Java): `ToolDefinition` (`name()`, `description()`,
/// `inputSchema()`), built with `ToolDefinition.builder()`.
final class ToolDefinition {
  /// The definition of the tool [name].
  const ToolDefinition({
    required this.name,
    required this.description,
    required this.inputSchema,
  });

  /// The name the model calls the tool by, unique among the tools of a
  /// request.
  final String name;

  /// What the tool does, for the model to decide when to call it.
  final String description;

  /// The JSON Schema of the arguments (an object schema).
  final Map<String, Object?> inputSchema;

  @override
  String toString() => 'ToolDefinition($name)';
}
