import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_client_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';

/// What an [McpClient] is made of, before it is made: the auto-configured
/// connection's values, which the `@McpSampling`, `@McpElicitation`, ...
/// methods and the application's [McpClientCustomizer] beans change.
///
/// ```dart
/// @Component()
/// class BooksRoots implements McpClientCustomizer {
///   @override
///   void customize(String name, McpClientSpec spec) {
///     if (name == 'files') {
///       spec.roots = [const McpRoot('file:///srv/books', name: 'books')];
///     }
///   }
/// }
/// ```
///
/// Spring AI (Java): the MCP Java SDK's `McpClient.AsyncSpec`.
final class McpClientSpec {
  /// The client of the connection [name] on [transport].
  McpClientSpec(
    this.name,
    this.transport, {
    required this.clientInfo,
    this.protocol = McpClientProtocol.legacy,
    this.requestTimeout = const Duration(seconds: 20),
    this.callTimeout,
    this.rootChangeNotification = true,
  });

  /// The connection's name.
  final String name;

  /// The revision it speaks.
  final McpClientProtocol protocol;

  /// How it reaches the server; a customizer may put another one here,
  /// such as a transport with an `authorization` header.
  McpClientTransport transport;

  /// Who the client is.
  McpImplementation clientInfo;

  /// How long a request may wait for its answer.
  Duration requestTimeout;

  /// How long a whole tool call may take, or `null` for no bound beyond
  /// [requestTimeout].
  Duration? callTimeout;

  /// The most times a 2026-07-28 request is asked again with input.
  int maxInputRounds = McpClient.defaultMaxInputRounds;

  /// Capabilities the client declares beyond those its roots and
  /// handlers make (experimental ones, extensions, URL elicitation).
  McpClientCapabilities capabilities = const McpClientCapabilities();

  /// The roots the client offers, or `null` to offer none. The 2026-07-28
  /// revision deprecates roots (they stay at least until the first
  /// revision on or after 2027-07-28); a 2026-07-28 connection gives them
  /// to the roots input requests of a multi round-trip request.
  List<McpRoot>? roots;

  /// Whether a change of the roots is told to the server.
  bool rootChangeNotification;

  /// Answers the server's sampling requests, or `null` to refuse them.
  McpSamplingHandler? sampling;

  /// Answers the server's elicitation requests, or `null` to refuse them.
  McpElicitationHandler? elicitation;

  /// Get the server's log messages.
  final List<McpClientConsumer<McpLoggingMessage>> loggingConsumers = [];

  /// Get the progress of the client's requests.
  final List<McpClientConsumer<McpProgressNotification>> progressConsumers = [];

  /// Get the server's tools each time they change.
  final List<McpClientConsumer<List<McpToolDefinition>>> toolsChangeConsumers =
      [];

  /// Get the server's resources each time they change.
  final List<McpClientConsumer<List<McpResourceDefinition>>>
  resourcesChangeConsumers = [];

  /// Get the server's prompts each time they change.
  final List<McpClientConsumer<List<McpPromptDefinition>>>
  promptsChangeConsumers = [];

  /// The client.
  McpClient build() => McpClient(
    name,
    transport,
    clientInfo: clientInfo,
    protocol: protocol,
    capabilities: capabilities,
    requestTimeout: requestTimeout,
    callTimeout: callTimeout,
    maxInputRounds: maxInputRounds,
    roots: roots,
    rootChangeNotification: rootChangeNotification,
    sampling: sampling,
    elicitation: elicitation,
    loggingConsumers: [...loggingConsumers],
    progressConsumers: [...progressConsumers],
    toolsChangeConsumers: [...toolsChangeConsumers],
    resourcesChangeConsumers: [...resourcesChangeConsumers],
    promptsChangeConsumers: [...promptsChangeConsumers],
  );
}

/// Changes the [McpClientSpec] of each auto-configured MCP client before
/// it is made, by the connection's name; the beans run in their order.
///
/// Spring AI (Java): `McpClientCustomizer<McpClient.AsyncSpec>` (and
/// `McpAsyncClientConfigurer`, which applies them).
abstract interface class McpClientCustomizer {
  /// The customizer that runs [customize].
  const factory McpClientCustomizer.of(
    void Function(String name, McpClientSpec spec) customize,
  ) = _FunctionClientCustomizer;

  /// Changes [spec], the client of the connection [name].
  void customize(String name, McpClientSpec spec);
}

final class _FunctionClientCustomizer implements McpClientCustomizer {
  const _FunctionClientCustomizer(this._customize);

  final void Function(String name, McpClientSpec spec) _customize;

  @override
  void customize(String name, McpClientSpec spec) => _customize(name, spec);
}
