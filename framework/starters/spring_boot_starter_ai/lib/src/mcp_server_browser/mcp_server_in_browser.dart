/// The bean a browser build with `spring.ai.mcp.server.enabled: true`
/// cannot create: its start fails with [message].
///
/// Spring AI (Java): none; a JVM always runs where a server can.
final class McpServerInBrowser {
  McpServerInBrowser._();

  /// Why the start failed, and what to do.
  static const message =
      'spring.ai.mcp.server.enabled is true in a browser build, where an MCP '
      'server cannot run: a browser page listens on no port (the HTTP '
      'transports are served by the web starter, which only native builds '
      'have) and has no stdin (stdio). Serve the MCP server from a Dart VM '
      'or AOT executable, or set spring.ai.mcp.server.enabled to false for '
      'the browser build.';
}
