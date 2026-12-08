/// What the tool loop needs to know about a tool besides its definition.
///
/// Spring AI (Java): `ToolMetadata` (`returnDirect()`), and 2.1's
/// `@Tool(requiresConfirmation = true)`.
final class ToolMetadata {
  /// The metadata of a tool.
  const ToolMetadata({
    this.returnDirect = false,
    this.requiresConfirmation = false,
  });

  /// Whether the tool's result goes straight to the caller instead of back
  /// to the model (only when every tool called in a round is so).
  final bool returnDirect;

  /// Whether a call waits for the application's decision (the user's yes
  /// or no) before it runs.
  final bool requiresConfirmation;
}
